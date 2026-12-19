# Supabase Edge Functions Setup

This directory contains Supabase Edge Functions for the Get A Job application.

## Functions

### generate-cover-letter

Proxies Gemini API requests to keep the API key secure on the server side. It uses the `gemini-3.5-flash-lite` model.

## Deployment

1. Install Supabase CLI:
```bash
npm install -g supabase
```

2. Login to Supabase:
```bash
supabase login
```

3. Link to your project:
```bash
supabase link --project-ref YOUR_PROJECT_REF
```

4. Set the Gemini API key as a secret:
```bash
supabase secrets set GEMINI_API_KEY=your-gemini-api-key-here
```

5. Create the usage table for rate limits. Run `supabase/cover_letter_usage.sql` once in the Supabase SQL editor.

6. Deploy the function:
```bash
supabase functions deploy generate-cover-letter
```

## Limits and settings

The function checks daily limits before it calls Gemini:
- Guest calls (anon key): 1 per IP per day.
- Signed-in calls (user access token): 25 per user per day.
- All calls together: 100 per day (kill switch).

You can change these with function secrets:
```bash
supabase secrets set GUEST_DAILY_LIMIT=1 USER_DAILY_LIMIT=25 GLOBAL_DAILY_LIMIT=100
```

Optional: set `IP_HASH_SALT` to a random string so IP hashes are unique to this project.

Limits are counted in UTC days. A failed request still uses one count.

Input checks: `jobTitle` max 200 characters, `company` max 200, `description` max 10,000. `resumeUrl` must point to a PDF in the `resumes` bucket of your own Supabase project (max 5 MB), else it is skipped or rejected.

## Testing Locally

1. Start Supabase locally:
```bash
supabase start
```

2. Serve the function:
```bash
supabase functions serve generate-cover-letter --env-file ./supabase/.env.local
```

3. Create `.env.local` with:
```
GEMINI_API_KEY=your-gemini-api-key-here
```

`supabase/.env.local` is gitignored. Do not commit it.

## Usage

The function is called automatically by the Flutter app when generating cover letters.

Endpoint: `https://YOUR_PROJECT.supabase.co/functions/v1/generate-cover-letter`
