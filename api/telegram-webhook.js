export default async function handler(req, res) {
  if (req.method !== "POST") {
    return res.status(405).json({ error: "Method not allowed" });
  }

  const secret = req.headers["x-telegram-bot-api-secret-token"];
  if (secret !== process.env.TELEGRAM_WEBHOOK_SECRET) {
    return res.status(401).json({ error: "Unauthorized" });
  }

  try {
    const body = req.body;

    const chatId = String(body?.message?.chat?.id || "");
    const allowed = (process.env.TELEGRAM_ALLOWED_CHAT_IDS || "")
      .split(",")
      .map((x) => x.trim());

    if (!allowed.includes(chatId)) {
      return res.status(401).json({ error: "Chat not authorized" });
    }

    const text = body?.message?.text || "";

    if (!text.startsWith("/add ")) {
      return res.status(200).json({ ok: true, ignored: true });
    }

    const payload = text.replace("/add ", "");
    const parts = payload.split("|").map((p) => p.trim());

    if (parts.length !== 6) {
      return res.status(200).json({
        ok: true,
        message: "Bad format. Use /add list | person | product | qty | amount | notes"
      });
    }

    const [list, person, product, qty, amount, notes] = parts;

    console.log("Telegram record received:", {
      list,
      person,
      product,
      qty,
      amount,
      notes,
      ownerUserId: process.env.TELEGRAM_OWNER_USER_ID
    });

    return res.status(200).json({
      ok: true,
      saved: {
        list,
        person,
        product,
        qty,
        amount,
        notes
      }
    });
  } catch (error) {
    console.error("Webhook crash:", error);
    return res.status(500).json({ error: "Internal server error" });
  }
}