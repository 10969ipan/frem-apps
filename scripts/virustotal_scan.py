"""Refresh the public Frem APK report without sending secrets to GitHub downloads."""
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import time
from urllib.error import HTTPError
from urllib.parse import quote, urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request, urlopen

VT = 'https://www.virustotal.com/api/v3'
REPO = '10969ipan/frem-apps'
APK = 'frem-apps.apk'
STATE = Path('docs/virustotal.json')
last_call = 0


class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args):
        return None


def vt(path, data=None, content_type='application/json', missing=False):
    global last_call
    url = path if path.startswith('https://') else VT + path
    if urlsplit(url).netloc != 'www.virustotal.com':
        raise ValueError('Unexpected upload host')
    for retry in range(3):
        time.sleep(max(0, last_call + 16 - time.monotonic()))
        last_call = time.monotonic()
        req = Request(url, data=data, headers={
            'x-apikey': os.environ['VT_API_KEY'], 'Content-Type': content_type})
        try:
            with build_opener(NoRedirect).open(req, timeout=120) as response:
                return json.load(response)['data']
        except HTTPError as error:
            if error.code == 404 and missing:
                return None
            if error.code != 429 or retry == 2:
                raise RuntimeError(f'VirusTotal HTTP {error.code}') from None
            time.sleep(65)


def latest():
    # GitHub's /latest endpoint excludes pre-releases. Use public metadata only.
    request = Request(f'https://api.github.com/repos/{REPO}/releases?per_page=100')
    if os.getenv('GH_TOKEN'):
        request.add_header('Authorization', 'Bearer ' + os.environ['GH_TOKEN'])
    with urlopen(request, timeout=30) as response:
        releases = json.load(response)
    for r in sorted(releases, key=lambda x: x['published_at'] or '', reverse=True):
        if r['draft'] or not re.fullmatch(r'v[\w.+-]+', r['tag_name']):
            continue
        for asset in r['assets']:
            if asset['name'] == APK and asset['state'] == 'uploaded':
                tag = r['tag_name']
                url = f'https://github.com/{REPO}/releases/download/{tag}/{APK}'
                if asset['browser_download_url'] != url:
                    raise ValueError('Unexpected asset URL')
                return tag, asset
    raise RuntimeError('No published Frem APK found')


def upload(blob):
    boundary = secrets.token_hex(20)
    body = (f'--{boundary}\r\nContent-Disposition: form-data; name="file"; '
            f'filename="{APK}"\r\nContent-Type: application/octet-stream\r\n\r\n')
    data = body.encode() + blob + f'\r\n--{boundary}--\r\n'.encode()
    url = vt('/files/upload_url') if len(blob) > 32_000_000 else '/files'
    return vt(url, data, 'multipart/form-data; boundary=' + boundary)


def counts(stats):
    # Only engines that returned a verdict belong in the denominator.
    malicious, suspicious = stats['malicious'], stats['suspicious']
    total = malicious + suspicious + stats['harmless'] + stats['undetected']
    if not total:
        raise ValueError('No completed verdicts')
    return malicious, suspicious, total


def render(tag, digest, attrs=None):
    report = f'https://www.virustotal.com/gui/file/{digest}/detection'
    state = dict(version=tag, sha256=digest, report=report, status='pending')
    message, color = 'Pending', '64748B'
    if attrs is not None:
        stats = attrs['last_analysis_stats']
        bad, suspect, total = counts(stats)
        message = f'{bad}/{total}'
        color = 'DC2626' if bad else 'D97706' if suspect else '2563EB'
        if suspect:
            message += f' + {suspect} suspicious'
        state.update(status='completed', stats=stats, analyzed=attrs['last_analysis_date'])
    label = quote(message, safe='')
    src = (f'https://img.shields.io/badge/VirusTotal-{label}-{color}'
           '?style=for-the-badge&amp;logo=virustotal&amp;logoColor=white&amp;labelColor=1E293B')
    badge = (f'    <a href="{report}" title="Frem {tag} · {APK}">'
             f'<img src="{src}" alt="VirusTotal · {message} · Frem {tag}" /></a>')
    updates = {}
    for name in ('README.md', 'README_EN.md'):
        path = Path(name)
        content, n = re.subn(r'^    <a href="https://www\.virustotal\.com/gui/file/.*?</a>$',
                             badge, path.read_text(encoding='utf8'), flags=re.M)
        if n != 1:
            raise ValueError(f'Expected one VirusTotal badge in {name}')
        updates[path] = content
    for path, content in updates.items():
        path.write_text(content, encoding='utf8')
    STATE.write_text(json.dumps(state, indent=2, sort_keys=True) + '\n', encoding='utf8')
    print(tag, message, report, flush=True)


def main():
    tag, asset = latest()
    with urlopen(asset['browser_download_url'], timeout=120) as response:
        blob = response.read()
    digest = hashlib.sha256(blob).hexdigest()
    if len(blob) != asset['size'] or asset['digest'] != 'sha256:' + digest:
        raise ValueError('APK integrity check failed')
    print('Verified', tag, digest, flush=True)
    path = '/files/' + digest
    rescan = os.getenv('RESCAN') == 'true'
    previous = json.loads(STATE.read_text()) if STATE.exists() else {}
    if previous.get('sha256') != digest:
        render(tag, digest)
    report = vt(path, missing=True)
    if not report or rescan:
        render(tag, digest)
        task = vt(path + '/analyse', b'') if report else upload(blob)
        for _ in range(25):
            time.sleep(20)
            analysis = vt('/analyses/' + task['id'])
            if analysis['attributes']['status'] == 'completed':
                attrs = analysis['attributes']
                render(tag, digest, {'last_analysis_stats': attrs['stats'],
                                     'last_analysis_date': attrs['date']})
                return
        raise TimeoutError('Analysis pending. Run the workflow again later.')
    if report['id'] != digest:
        raise ValueError('Report hash mismatch')
    render(tag, digest, report['attributes'])


if __name__ == '__main__':
    main()
