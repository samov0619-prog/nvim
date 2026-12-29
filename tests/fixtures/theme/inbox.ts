type Message = {
  id: string
  author: string
  text: string
  unread: boolean
}

const byId = new Map<string, Message>()
const pending = new Set<string>()

// Ignore duplicate deliveries before updating the inbox.
export function receive(message: Message): void {
  const previous = byId.get(message.id)
  if (previous?.text === message.text) return

  byId.set(message.id, message)
  if (message.unread) {
    pending.add(message.id)
  }
}

export async function markAsRead(id: string): Promise<void> {
  const response = await fetch(`/messages/${encodeURIComponent(id)}/read`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ id, unread: false }),
  })

  if (!response.ok) throw new Error(`Request failed: ${response.status}`)
  pending.delete(id)
}

export function summaries(limit = 10): string[] {
  return [...byId.values()]
    .filter(({ author }) => !/^bot-/i.test(author))
    .slice(0, limit)
    .map(({ author, text }) => `${author}: ${text}`)
}
