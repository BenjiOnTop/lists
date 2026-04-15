# Telegram setup guide

End-to-end steps to get the `/add` command working from your phone.
Follow these in order — each step depends on the previous one.

---

## 1. Create the Supabase project

1. Go to <https://supabase.com> → **New project**.
2. Pick a name + strong DB password, choose the region closest to you.
3. Once the project is ready, open **SQL editor** → **New query**, paste
   the contents of `supabase/schema.sql`, and run it. This creates the
   `records` table, indexes, trigger, and RLS policies.
4. Open **Project settings → API** and copy these three values, you
   will need them in later steps:

   | Env var                    | Where to find it                        |
   | -------------------------- | --------------------------------------- |
   | `SUPABASE_URL`             | Project URL                             |
   | `SUPABASE_ANON_KEY`        | `anon` `public` key                     |
   | `SUPABASE_SERVICE_ROLE_KEY`| `service_role` `secret` key (⚠ private) |

> The `service_role` key bypasses RLS. Never put it in the frontend,
> never commit it to git — it only belongs in the serverless function's
> environment variables on Vercel.

---

## 2. Create your login user and grab its UUID

The Telegram bot writes records *on behalf of* your dashboard user, so
it needs your Supabase user ID.

1. In Supabase, open **Authentication → Users → Add user** and create
   yourself with an email + password (this is the login you'll use on
   the web dashboard too).
2. Click the user row and copy the **UID** (a UUID like
   `8f0a…-…-…-…-…`). Save it as:

   ```
   TELEGRAM_OWNER_USER_ID = <the uuid you just copied>
   ```

---

## 3. Create the Telegram bot

1. In Telegram, open a chat with **@BotFather**.
2. Send `/newbot`, follow the prompts, pick a name and a username.
3. BotFather replies with an HTTP API token that looks like
   `123456789:AAEx…`. Save it as:

   ```
   TELEGRAM_BOT_TOKEN = 123456789:AAEx…
   ```
4. (Optional) send `/setcommands` to BotFather to register the
   autocomplete for `/add`. Paste:
   ```
   add - add a record: /add [fizzy|leafs|horses|blocks|party] | person | product | qty | amount | notes
   ```

---

## 4. Lock the bot to your own chat

Telegram bots are public by default — anyone who finds the username can
DM them. We restrict the webhook to specific chat IDs so only you can
write to your database.

1. Open a chat with your new bot and send any message (e.g. `hi`).
2. In a browser visit:
   ```
   https://api.telegram.org/bot<TELEGRAM_BOT_TOKEN>/getUpdates
   ```
3. Find `"chat":{"id": 123456789, …}` in the JSON. That number is your
   personal chat ID. Save it as:

   ```
   TELEGRAM_ALLOWED_CHAT_IDS = 123456789
   ```

   (Comma-separate if you want multiple — e.g. your personal chat and a
   private group: `123456789,-1001122334455`.)

---

## 5. Deploy to Vercel

1. Push the `product-tracker/` folder to a git repo (GitHub, GitLab,
   etc.).
2. On <https://vercel.com> → **New Project**, import the repo and set
   the **Root directory** to `product-tracker`.
3. Under **Environment variables**, add everything you collected:

   | Key                          | Example value                           |
   | ---------------------------- | --------------------------------------- |
   | `SUPABASE_URL`               | `https://abcd1234.supabase.co`          |
   | `SUPABASE_ANON_KEY`          | `eyJhbGciOi…` (anon / public)           |
   | `SUPABASE_SERVICE_ROLE_KEY`  | `eyJhbGciOi…` (service_role / secret)   |
   | `TELEGRAM_BOT_TOKEN`         | `123456789:AAEx…`                       |
   | `TELEGRAM_WEBHOOK_SECRET`    | a long random string you make up        |
   | `TELEGRAM_ALLOWED_CHAT_IDS`  | `123456789`                             |
   | `TELEGRAM_OWNER_USER_ID`     | UUID of your Supabase user              |

   For `TELEGRAM_WEBHOOK_SECRET`, generate anything you like, for
   example in a terminal:
   ```
   openssl rand -hex 32
   ```

4. Click **Deploy**. When it finishes, note the production URL, e.g.
   `https://my-tracker.vercel.app`. The webhook endpoint is:

   ```
   https://my-tracker.vercel.app/api/telegram-webhook
   ```

---

## 6. Point Telegram at your webhook

Run this once (replace the placeholders with your real values). You can
paste it straight into a browser URL bar:

```
https://api.telegram.org/bot<TELEGRAM_BOT_TOKEN>/setWebhook?url=https://my-tracker.vercel.app/api/telegram-webhook&secret_token=<TELEGRAM_WEBHOOK_SECRET>&drop_pending_updates=true
```

You should get back `{"ok":true,"result":true,"description":"Webhook was set"}`.

To verify Telegram is happy:
```
https://api.telegram.org/bot<TELEGRAM_BOT_TOKEN>/getWebhookInfo
```
The response should show your Vercel URL and `"pending_update_count":0`.
If `last_error_message` is populated, read it — it usually tells you
exactly what's wrong (wrong URL, bad secret, function crashed, etc.).

---

## 7. Send a test message

In your Telegram chat with the bot, send:

```
/add fizzy | Alice | 500ml bottle | 2 | 30 | paid half upfront
```

Message format, pipe-separated:

```
/add [list] | [person] | [product] | [quantity] | [amount_owed] | [notes]
```

Valid `[list]` values:

| You type   | Goes into the list  |
| ---------- | ------------------- |
| `fizzy`    | Fizzy cola          |
| `leafs`    | Leafs               |
| `horses`   | Horses              |
| `blocks`   | Blocks              |
| `party`    | Party twist         |

The bot replies with a confirmation like:

```
✅ Saved to "Fizzy cola"
Alice · 500ml bottle ×2 · $30.00
```

Open the dashboard (`https://my-tracker.vercel.app`), sign in with the
email/password from step 2, and the record should appear instantly.

---

## Troubleshooting

**Bot doesn't reply at all**
- `getWebhookInfo` → `last_error_message` is the first place to look.
- Check the Vercel **Deployments → Functions → Logs** tab for the
  `api/telegram-webhook` function. A Python/JS traceback there tells
  you what crashed.
- Make sure `TELEGRAM_WEBHOOK_SECRET` matches exactly between the
  `setWebhook` call and the Vercel env var — Telegram sends it in the
  `X-Telegram-Bot-Api-Secret-Token` header on every request, and the
  function rejects requests where it doesn't match.

**Bot replies "⛔ not authorized"**
- Your chat ID isn't in `TELEGRAM_ALLOWED_CHAT_IDS`. Re-run step 4 and
  redeploy (or update the env var in Vercel and redeploy).

**Bot replies "bad format"**
- The message must start with `/add` and have exactly 5 pipe
  separators. Notes can be empty but the trailing pipe still has to be
  there:
  ```
  /add samples | Bob | sticker pack | 1 | 0 |
  ```

**Record saved but dashboard is empty**
- You're probably logged in as a different Supabase user than
  `TELEGRAM_OWNER_USER_ID`. RLS shows each user only their own rows.
  Either log in with the matching user, or update the env var to the
  UUID of the account you actually use.

**Rotating the bot token**
- If the token ever leaks, send `/revoke` to BotFather, paste the new
  token into Vercel, redeploy, then run `setWebhook` again with the new
  token in the URL.
