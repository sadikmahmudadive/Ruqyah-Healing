// Vercel entry point: all requests are rewritten here (see vercel.json). The
// app itself is compiled to dist/ by `npm run build`.
module.exports = require('../dist/serverless').default;
