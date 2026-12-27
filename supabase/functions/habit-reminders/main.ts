import {handler} from './index.ts';

// Set the digest in the deployment copy only when environment settings are unavailable.
const mailDigest = Deno.env.get('HABIT_MAIL_DIGEST');
Deno.serve(request => handler(request, {mailDigest}));
