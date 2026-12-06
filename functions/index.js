const functions = require('firebase-functions');
const admin = require('firebase-admin');
const axios = require('axios');

admin.initializeApp();

/**
 * Secure Firebase Cloud Function Proxy for Anthropic Claude API
 * Prevents embedding secret Anthropic API key inside client application code.
 */
exports.claudeProxy = functions.https.onRequest(async (req, res) => {
  // Set CORS headers
  res.set('Access-Control-Allow-Origin', '*');
  res.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.set('Access-Control-Allow-Headers', 'Content-Type, Authorization, x-api-key');

  if (req.method === 'OPTIONS') {
    res.status(204).send('');
    return;
  }

  if (req.method !== 'POST') {
    res.status(405).json({ error: 'Method not allowed. Use POST.' });
    return;
  }

  try {
    // Secret Key retrieved securely from Firebase environment or Secret Manager
    const apiKey = process.env.CLAUDE_API_KEY || functions.config().claude?.apikey;

    if (!apiKey) {
      res.status(500).json({ error: 'Claude API Key is not configured in Firebase secrets.' });
      return;
    }

    const { model, max_tokens, system, tools, messages } = req.body;

    // Proxy request to Anthropic API
    const response = await axios.post(
      'https://api.anthropic.com/v1/messages',
      {
        model: model || 'claude-3-5-sonnet-20241022',
        max_tokens: max_tokens || 1024,
        system: system || 'You are AIT desktop assistant.',
        tools: tools || [],
        messages: messages || [],
      },
      {
        headers: {
          'content-type': 'application/json',
          'x-api-key': apiKey,
          'anthropic-version': '2023-06-01',
        },
      }
    );

    res.status(200).json(response.data);
  } catch (error) {
    console.error('Claude Proxy Error:', error.response?.data || error.message);
    res.status(error.response?.status || 500).json({
      error: 'Failed to communicate with Claude API',
      details: error.response?.data || error.message,
    });
  }
});
