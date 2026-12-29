/**
 * Frem Studio — Free Cloudflare Workers AI Backend
 *
 * Endpoints:
 *   GET  /health     -> Verify Worker status & available free AI models
 *   POST /inpaint    -> Generative Object Removal using FREE Cloudflare Workers AI
 *                       (`@cf/runwayml/stable-diffusion-v1-5-inpainting`)
 *                       Accepts multipart/form-data: `image` (512x512 JPEG/PNG) + `mask` (512x512 PNG, white=erase)
 *   POST /text-edit  -> Natural-language photo editing sliders using FREE Cloudflare
 *                       Workers AI (`@cf/meta/llama-3.1-8b-instruct`) or optional server-side `GEMINI_API_KEY`
 *
 * Free Tier: 10,000 Neurons/day on Cloudflare Free Plan (no credit card required).
 */

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, X-Frem-App-Token',
};

function jsonResponse(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json',
      ...CORS_HEADERS,
    },
  });
}

function isAuthorized(request, env) {
  if (!env.FREM_APP_SECRET) return true;
  const token = request.headers.get('X-Frem-App-Token') || '';
  return token === env.FREM_APP_SECRET;
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '') || '/';

    if (path === '/' || path === '/health') {
      return jsonResponse({
        ok: true,
        service: 'frem-ai-worker',
        inpaintModel: '@cf/runwayml/stable-diffusion-v1-5-inpainting',
        textModel: env.GEMINI_API_KEY
          ? 'gemini-2.5-flash (server secret)'
          : '@cf/meta/llama-3.1-8b-instruct',
      });
    }

    if (!isAuthorized(request, env)) {
      return jsonResponse({ error: 'Unauthorized' }, 401);
    }

    if (path === '/inpaint' && request.method === 'POST') {
      return handleInpaint(request, env);
    }

    if (path === '/text-edit' && request.method === 'POST') {
      return handleTextEdit(request, env);
    }

    return jsonResponse({ error: 'Not Found' }, 404);
  },
};

async function handleInpaint(request, env) {
  try {
    if (!env.AI) {
      return jsonResponse(
        { error: 'Cloudflare Workers AI binding [ai] belum aktif di wrangler.toml.' },
        500,
      );
    }

    const contentType = request.headers.get('Content-Type') || '';
    let imageBytes;
    let maskBytes;
    let customPrompt = '';

    if (contentType.includes('multipart/form-data')) {
      const form = await request.formData();
      const imageFile = form.get('image');
      const maskFile = form.get('mask');
      customPrompt = (form.get('prompt') || '').toString().trim();

      if (!imageFile || !maskFile) {
        return jsonResponse(
          { error: 'Field multipart "image" dan "mask" wajib dikirim.' },
          400,
        );
      }
      imageBytes = new Uint8Array(await imageFile.arrayBuffer());
      maskBytes = new Uint8Array(await maskFile.arrayBuffer());
    } else {
      const body = await request.json();
      if (!body.image_b64 || !body.mask_b64) {
        return jsonResponse(
          { error: 'JSON harus menyertakan "image_b64" dan "mask_b64".' },
          400,
        );
      }
      imageBytes = base64ToUint8Array(body.image_b64);
      maskBytes = base64ToUint8Array(body.mask_b64);
      customPrompt = (body.prompt || '').toString().trim();
    }

    const prompt =
      customPrompt ||
      'clean empty natural background seamlessly continuing the surrounding environment, matching wall texture, furniture, floor, natural ambient lighting, realistic shadows, authentic photograph, high detail';

    const negativePrompt =
      'person, people, human, body, silhouette, dark blob, gray smudge, blurry patch, watermark, text distortion, cartoon, painting, extra objects, artifacts';

    const resultStream = await env.AI.run(
      '@cf/runwayml/stable-diffusion-v1-5-inpainting',
      {
        prompt,
        negative_prompt: negativePrompt,
        image: Array.from(imageBytes),
        mask: Array.from(maskBytes),
        num_steps: 20,
        strength: 0.96,
        guidance: 7.5,
        width: 512,
        height: 512,
      },
    );

    return new Response(resultStream, {
      status: 200,
      headers: {
        'Content-Type': 'image/png',
        'X-Frem-AI-Engine': 'cloudflare-sd15-inpainting',
        ...CORS_HEADERS,
      },
    });
  } catch (err) {
    return jsonResponse(
      { error: err?.message || 'Gagal menjalankan inpainting di Cloudflare Workers AI.' },
      500,
    );
  }
}

async function handleTextEdit(request, env) {
  try {
    const body = await request.json();
    const userPrompt = (body?.prompt || '').toString().trim();
    if (!userPrompt) {
      return jsonResponse({ error: 'Prompt tidak boleh kosong.' }, 400);
    }

    const sysPrompt = `You are a mobile photo colorist for Frem Studio.
Convert the user's request into a compact JSON object with ONLY the fields to change:
{
  "summary": "short 1-sentence summary in the user's language",
  "exposureEv": number (-2.0 to 2.0),
  "contrast": number (-100 to 100),
  "highlights": number (-100 to 100),
  "shadows": number (-100 to 100),
  "temperatureK": integer (2800 to 8800),
  "tint": number (-100 to 100),
  "saturation": number (-100 to 100),
  "vibrance": number (-100 to 100),
  "texture": number (-100 to 100),
  "clarity": number (-100 to 100),
  "dehaze": number (-100 to 100),
  "vignette": number (-100 to 100),
  "grain": number (0 to 100),
  "glow": number (0 to 100),
  "sharpen": number (0 to 100),
  "lensBlur": number (0 to 100),
  "shadowHue": number (0 to 360),
  "shadowSat": number (0 to 100),
  "highlightHue": number (0 to 360),
  "highlightSat": number (0 to 100),
  "presetId": one of ["natural","filmic","noir","nordic","cobalt","kodak_gold","fuji_velvet","matte_fade","golden_hour","soft_peach","creamy_studio","teal_orange","cyber_neon","moody_forest","vintage_sepia","silver_bw","high_key_mono","vivid_pop"]
}
Return ONLY valid JSON without markdown code fences.`;

    // If developer set GEMINI_API_KEY secret on Cloudflare, use Gemini; else free Llama 3.1 on Workers AI
    if (env.GEMINI_API_KEY) {
      const gResp = await fetch(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent',
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': env.GEMINI_API_KEY,
          },
          body: JSON.stringify({
            contents: [{ parts: [{ text: `${sysPrompt}\nUser request: "${userPrompt}"` }] }],
            generationConfig: { responseMimeType: 'application/json', temperature: 0.3 },
          }),
        },
      );
      if (gResp.ok) {
        const gJson = await gResp.json();
        const text = gJson?.candidates?.[0]?.content?.parts?.[0]?.text;
        if (text) {
          return jsonResponse(JSON.parse(extractJson(text)));
        }
      }
    }

    const aiResp = await env.AI.run('@cf/meta/llama-3.1-8b-instruct', {
      messages: [
        { role: 'system', content: sysPrompt },
        { role: 'user', content: userPrompt },
      ],
      temperature: 0.25,
      max_tokens: 350,
    });
    const rawText = aiResp?.response || '{}';
    return jsonResponse(JSON.parse(extractJson(rawText)));
  } catch (err) {
    return jsonResponse(
      { error: err?.message || 'Gagal memproses AI Edit Teks.' },
      500,
    );
  }
}

function extractJson(raw) {
  const cleaned = raw.replace(/```json|```/g, '').trim();
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start >= 0 && end > start) {
    return cleaned.slice(start, end + 1);
  }
  return cleaned;
}

function base64ToUint8Array(b64) {
  const bin = atob(b64);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) {
    bytes[i] = bin.charCodeAt(i);
  }
  return bytes;
}
