.pragma library

// Telegram Desktop puts the chat title in the summary and the sender in the body.
function chatKey(notification) {
    const title = notification.summary.trim()
    if (!title || /^(telegram( desktop)?|notification)$/i.test(title)) return ""
    if (!/^telegram( desktop)?$/i.test(notification.appName.trim())
            && !/^org\.telegram\.desktop$/i.test(notification.desktopEntry)) return ""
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
