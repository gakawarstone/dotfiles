import QtQuick

Canvas {
    required property bool clockOnly
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const glow = ctx.createRadialGradient(width/2, height*.42, 0, width/2, height*.42, height*.74)
        glow.addColorStop(0, "#39304b")
        glow.addColorStop(.64, "#222235")
        glow.addColorStop(1, "#1e1e2e")
        ctx.fillStyle = glow
        ctx.fillRect(0, 0, width, height)

        let seed = clockOnly ? 3001 : 1219
        function random() {
            seed = seed * 16807 % 2147483647
            return seed / 2147483647
        }
        const colors = ["#cba6f7", "#b4befe", "#f9e2af", "#89dceb"]
        for (let i = 0; i < 145; ++i) {
            const x = random() * width, y = random() * height
            if (Math.abs(x-width/2) < 280 && Math.abs(y-height/2) < 250)
                continue
            const r = i % 9 === 0 ? 5 + random()*7 : 1 + random()*1.5
            ctx.fillStyle = colors[i % 4]
            ctx.globalAlpha = .23 + random()*.62
            ctx.beginPath()
            if (i % 9 === 0) {
                ctx.moveTo(x, y-r)
                ctx.quadraticCurveTo(x, y, x+r, y)
                ctx.quadraticCurveTo(x, y, x, y+r)
                ctx.quadraticCurveTo(x, y, x-r, y)
                ctx.quadraticCurveTo(x, y, x, y-r)
            } else {
                ctx.arc(x, y, r, 0, 2*Math.PI)
            }
            ctx.fill()
        }

        ctx.translate(width/2, height/2 - (clockOnly ? 0 : 104))
        ctx.rotate(-Math.PI/10)
        function ring(w, h, opacity) {
            ctx.globalAlpha = opacity
            ctx.strokeStyle = "#cba6f7"
            ctx.lineWidth = 1.6
            ctx.beginPath()
            ctx.ellipse(-w/2, -h/2, w, h)
            ctx.stroke()
        }
        function planet(x, y, size, color) {
            ctx.globalAlpha = 1
            ctx.fillStyle = color
            ctx.beginPath()
            ctx.arc(x, y, size, 0, Math.PI*2)
            ctx.fill()
        }
        if (clockOnly) {
            ring(1040, 512, .3)
            planet(450, 128, 24, "#f5c2e7")
        } else {
            ring(416, 152, .48)
            ring(528, 224, .2)
            planet(-208, 0, 8, "#f5c2e7")
            planet(208, 0, 13, "#b4befe")
            planet(-229, -56, 6, "#f9e2af")
        }
    }
}
