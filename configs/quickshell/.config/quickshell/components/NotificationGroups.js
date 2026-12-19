.pragma library

function isT3(notification) {
    return /^(?:com\.t3tools\.)?t3[ -]?code(?:[ -]\(?nightly\)?)?$/i.test(notification.appName.trim())
}

function isTelegram(notification) {
    return /^telegram( desktop)?$/i.test(notification.appName.trim())
        || /^org\.telegram\.desktop$/i.test(notification.desktopEntry)
}

function isDiscord(notification) {
    const client = /^(discord|legcord|com\.discordapp\.Discord|app\.legcord\.Legcord)$/i
    return client.test(notification.appName.trim()) || client.test(notification.desktopEntry)
}

function isMailCraft(notification) {
    const client = /^(io\.github\.billsecond\.)?mailcraft$/i
    return client.test(notification.appName.trim()) || client.test(notification.desktopEntry)
}

function chatKey(notification) {
    const title = notification.summary.trim()
    // Keep the full summary in the key so matching channel names on different servers stay separate.
    if (isDiscord(notification))
        return !title || /^(discord|legcord|notification)$/i.test(title) ? ""
            : (notification.desktopEntry || notification.appName) + "\n" + title

    // Telegram Desktop puts the chat title in the summary and the sender in the body.
    if (!title || /^(telegram( desktop)?|notification)$/i.test(title)) return ""
    if (!isTelegram(notification)) return ""
    return (notification.desktopEntry || notification.appName) + "\n" + title
}

function isZamay(title) {
    // The title can end in a decorative Z or a custom emoji.
    return /^мир\s+труд\s+замай(?:\s*(?:z|[^\wа-яё\s])+)?$/i.test(title.trim())
}

// Input and group members are in arrival order. Move updated chats to the end.
function groups(notifications) {
    const result = new Map()
    for (const notification of notifications) {
        const key = chatKey(notification) || notification.id
        const group = result.get(key) || []
        group.push(notification)
        result.delete(key)
        result.set(key, group)
    }
    return result
}
