.pragma library

function amount(value) {
    return value ? value.replace(".", ",") + " €" : ""
}

function dateLabel(value) {
    return value.slice(8, 10) + "." + value.slice(5, 7)
}

function dateRange(start, end) {
    const firstDate = start.slice(0, 4) === end.slice(0, 4)
        ? dateLabel(start) : dateLabel(start) + "." + start.slice(0, 4)
    return firstDate + " – " + dateLabel(end) + "." + end.slice(0, 4)
}

function terms(offer) {
    if (offer.multiBuy)
        return "При покупке нескольких упаковок"
    if (offer.limited || offer.hasTerms)
        return "Условия и ограничения на сайте Kaufland"
    return ""
}
