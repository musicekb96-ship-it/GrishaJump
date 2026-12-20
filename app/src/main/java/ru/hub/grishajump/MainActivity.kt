package ru.hub.grishajump

import android.app.Activity
import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.MotionEvent
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Color
import android.graphics.RectF
import kotlin.random.Random

class MainActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility =
            View.SYSTEM_UI_FLAG_FULLSCREEN or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION or
            View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
        showIntro()
    }

    private fun showIntro() {
        setContentView(IntroView(this) { showMenu() })
    }

    private fun showMenu() {
        setContentView(MenuView(this) { setContentView(GameView(this)) })
    }
}

private class IntroView(context: Context, private val onFinished: () -> Unit) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val start = System.nanoTime()
    private var finished = false

    override fun onDraw(c: Canvas) {
        super.onDraw(c)
        val w = width.toFloat()
        val h = height.toFloat()
        if (w <= 0f || h <= 0f) return
        c.drawColor(Color.rgb(9, 17, 38))
        p.shader = android.graphics.LinearGradient(0f, 0f, w, h,
            Color.rgb(19, 53, 91), Color.rgb(37, 17, 66), android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, w, h, p)
        p.shader = null
        val t = (System.nanoTime() - start) / 1_000_000_000f
        val cx = w * .5f
        val cy = h * .53f
        val bounce = kotlin.math.abs(kotlin.math.sin(t * 5.2f)) * h * .035f
        val lean = kotlin.math.sin(t * 5.2f) * 9f
        // Temporary animated 2D stand-in for the final Blender character.
        p.color = Color.argb(55, 0, 0, 0)
        c.drawOval(cx - 78f, cy + 112f, cx + 78f, cy + 135f, p)
        c.save()
        c.translate(cx, cy - bounce)
        c.rotate(lean)
        p.color = Color.rgb(38, 58, 88)
        c.drawRoundRect(RectF(-36f, 12f, 36f, 103f), 22f, 22f, p)
        p.color = Color.rgb(244, 190, 132)
        c.drawCircle(0f, -24f, 39f, p)
        p.color = Color.rgb(25, 30, 43)
        c.drawArc(RectF(-42f, -68f, 42f, -4f), 180f, 180f, true, p)
        c.drawRect(-42f, -38f, 42f, -27f, p)
        p.color = Color.WHITE
        p.textSize = 13f
        p.textAlign = Paint.Align.CENTER
        c.drawText("ПТТ", 0f, -42f, p)
        p.color = Color.rgb(35, 40, 55)
        c.drawCircle(-13f, -28f, 4f, p)
        c.drawCircle(13f, -28f, 4f, p)
        p.color = Color.rgb(255, 214, 154)
        p.strokeWidth = 5f
        p.strokeCap = Paint.Cap.ROUND
        val armSwing = kotlin.math.sin(t * 7f) * 42f
        c.save()
        c.rotate(-55f + armSwing, -30f, 27f)
        c.drawLine(-30f, 27f, -58f, 75f, p)
        c.restore()
        c.save()
        c.rotate(55f - armSwing, 30f, 27f)
        c.drawLine(30f, 27f, 58f, 75f, p)
        c.restore()
        p.color = Color.rgb(29, 37, 56)
        val legSwing = kotlin.math.sin(t * 7f) * 28f
        c.save()
        c.rotate(legSwing, -16f, 92f)
        c.drawRoundRect(RectF(-25f, 86f, -8f, 139f), 8f, 8f, p)
        c.restore()
        c.save()
        c.rotate(-legSwing, 16f, 92f)
        c.drawRoundRect(RectF(8f, 86f, 25f, 139f), 8f, 8f, p)
        c.restore()
        c.restore()
        p.color = Color.WHITE
        p.textAlign = Paint.Align.CENTER
        p.textSize = 46f
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        c.drawText("GRISHAJUMP", cx, h * .16f, p)
        p.textSize = 17f
        p.typeface = android.graphics.Typeface.DEFAULT_BOLD
        p.color = Color.rgb(190, 211, 240)
        c.drawText("ГРИША ВЫХОДИТ НА СТАРТ!", cx, h * .23f, p)
        p.color = Color.argb(170, 255, 255, 255)
        p.textSize = 14f
        c.drawText("ПРЕДСТАВЛЯЕТ СВОЙ ТАНЕЦ", cx, h * .88f, p)
        if (t >= 3.8f && !finished) {
            finished = true
            post { onFinished() }
        } else {
            postInvalidateOnAnimation()
        }
    }
}

private class MenuView(context: Context, private val onPlay: () -> Unit) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val play = RectF()
    override fun onDraw(c: Canvas) {
        super.onDraw(c)
        val w = width.toFloat()
        val h = height.toFloat()
        c.drawColor(Color.rgb(10, 20, 43))
        p.shader = android.graphics.LinearGradient(0f, 0f, w, h,
            Color.rgb(20, 68, 105), Color.rgb(42, 24, 75), android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, w, h, p)
        p.shader = null
        p.color = Color.argb(35, 255, 255, 255)
        c.drawCircle(w * .82f, h * .28f, h * .32f, p)
        p.color = Color.WHITE
        p.textAlign = Paint.Align.CENTER
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        p.textSize = 48f
        c.drawText("GRISHAJUMP", w * .5f, h * .25f, p)
        p.typeface = android.graphics.Typeface.DEFAULT
        p.textSize = 19f
        p.color = Color.rgb(205, 220, 244)
        c.drawText("ПРИКЛЮЧЕНИЕ ГРИШИ НАЧИНАЕТСЯ", w * .5f, h * .34f, p)
        play.set(w * .34f, h * .49f, w * .66f, h * .66f)
        p.color = Color.rgb(255, 183, 64)
        c.drawRoundRect(play, 25f, 25f, p)
        p.color = Color.rgb(38, 35, 53)
        p.textSize = 27f
        p.typeface = android.graphics.Typeface.DEFAULT_BOLD
        c.drawText("ИГРАТЬ", w * .5f, h * .60f, p)
        p.color = Color.argb(190, 255, 255, 255)
        p.textSize = 14f
        p.typeface = android.graphics.Typeface.DEFAULT
        c.drawText("Первая версия • Android", w * .5f, h * .85f, p)
    }
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_UP && play.contains(event.x, event.y)) {
            onPlay()
            return true
        }
        return true
    }
}

private data class Platform(var x: Float, var y: Float, var w: Float, var moving: Boolean = false)
private data class Hazard(var x: Float, var y: Float, var r: Float)

private class GameView(context: Context) : View(context) {
    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)
    private val platforms = mutableListOf<Platform>()
    private val hazards = mutableListOf<Hazard>()
    private var playerX = 0f
    private var playerY = 0f
    private var vx = 0f
    private var vy = 0f
    private var score = 0
    private var best = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
        .getInt("best_score", 0)
    private var gameOver = false
    private var started = false
    private var initialized = false
    private var animTime = 0f
    private var touchX = -1f
    private var world = 0
    private val gravity = 1850f
    private val jumpVelocity = -920f
    private var lastTime = System.nanoTime()

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (width == 0 || height == 0) return
        if (!initialized) reset()
        val now = System.nanoTime()
        val dt = ((now - lastTime) / 1_000_000_000f).coerceIn(0f, 0.035f)
        lastTime = now
        animTime += dt
        if (started && !gameOver) update(dt)
        drawGame(canvas)
        postInvalidateOnAnimation()
    }

    private fun reset(startGame: Boolean = false) {
        initialized = true
        gameOver = false
        started = startGame
        score = 0
        playerX = width / 2f
        playerY = height * .68f
        vx = 0f
        vy = jumpVelocity
        platforms.clear()
        hazards.clear()
        platforms.add(Platform(width * .25f, height * .78f, width * .5f))
        var y = height * .66f
        while (y > -height) {
            platforms.add(Platform(Random.nextFloat() * width * .72f, y, width * .22f + 35f,
                Random.nextFloat() < .18f))
            y -= height * (.12f + Random.nextFloat() * .08f)
        }
    }

    private fun update(dt: Float) {
        if (touchX >= 0f) vx += ((touchX - playerX) * 7f - vx) * (dt * 5f).coerceAtMost(1f)
        else vx *= .985f
        playerX += vx * dt
        if (playerX < -24f) playerX = width + 24f
        if (playerX > width + 24f) playerX = -24f
        vy += gravity * dt
        playerY += vy * dt

        if (vy > 0f) {
            platforms.forEach {
                if (playerX + 22 > it.x && playerX - 22 < it.x + it.w &&
                    playerY + 22 >= it.y && playerY + 22 <= it.y + vy * dt + 12f) {
                    playerY = it.y - 22
                    vy = jumpVelocity * (1f + (score / 2500f).coerceAtMost(.22f))
                }
            }
        }

        val line = height * .42f
        if (playerY < line) {
            val shift = line - playerY
            playerY = line
            platforms.forEach { it.y += shift }
            hazards.forEach { it.y += shift }
            score += shift.toInt()
        }

        platforms.forEach {
            if (it.moving) it.x += kotlin.math.sin(System.nanoTime() / 450_000_000.0).toFloat() * 1.3f
        }
        platforms.removeAll { it.y > height + 30 }
        hazards.removeAll { it.y > height + 40 }

        while (platforms.size < 13) {
            val top = platforms.minOfOrNull { it.y } ?: 0f
            val py = top - height * (.12f + Random.nextFloat() * .075f)
            platforms.add(Platform(Random.nextFloat() * (width - 100f), py,
                width * (.16f + Random.nextFloat() * .12f), Random.nextFloat() < .22f))
            if (score > 700 && Random.nextFloat() < .12f)
                hazards.add(Hazard(Random.nextFloat() * width, py - 35f, 17f))
        }

        world = (score / 1800) % 5
        val hitHazard = hazards.any {
            val dx = playerX - it.x
            val dy = playerY - it.y
            dx * dx + dy * dy < (it.r + 18f) * (it.r + 18f)
        }
        if (playerY > height + 60 || hitHazard) {
            gameOver = true
            if (score > best) {
                best = score
                context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
                    .edit().putInt("best_score", best).apply()
            }
        }
    }

    private fun drawBackground(c: Canvas) {
        val w = width.toFloat()
        val h = height.toFloat()
        val bg = intArrayOf(
            Color.rgb(10, 30, 58), Color.rgb(8, 35, 34), Color.rgb(9, 10, 38),
            Color.rgb(11, 20, 43), Color.rgb(18, 15, 34)
        )
        c.drawColor(bg[world])
        when (world) {
            0 -> {
                // Blizzard: aurora, distant icy ridges and snow-covered peaks.
                paint.color = Color.argb(65, 75, 255, 210)
                val aurora = android.graphics.Path().apply {
                    moveTo(0f, h * .12f); cubicTo(w*.25f, h*.02f, w*.55f, h*.22f, w, h*.08f)
                    lineTo(w, h*.18f); cubicTo(w*.55f, h*.31f, w*.25f, h*.10f, 0f, h*.24f); close()
                }
                c.drawPath(aurora, paint)
                paint.color = Color.rgb(35, 78, 112)
                val ridge = android.graphics.Path().apply {
                    moveTo(0f,h*.55f); lineTo(w*.22f,h*.30f); lineTo(w*.38f,h*.52f)
                    lineTo(w*.62f,h*.27f); lineTo(w*.82f,h*.49f); lineTo(w,h*.34f)
                    lineTo(w,h); lineTo(0f,h); close()
                }
                c.drawPath(ridge,paint)
                paint.color = Color.rgb(190, 224, 239)
                val snow = android.graphics.Path().apply {
                    moveTo(0f,h*.76f); lineTo(w*.19f,h*.49f); lineTo(w*.32f,h*.65f)
                    lineTo(w*.60f,h*.43f); lineTo(w*.77f,h*.62f); lineTo(w,h*.48f)
                    lineTo(w,h); lineTo(0f,h); close()
                }
                c.drawPath(snow,paint)
                paint.color = Color.argb(170, 230, 248, 255)
                for (i in 0..34) c.drawCircle(((i*97)%width).toFloat(), ((i*173+score/3)%height).toFloat(), 2.2f, paint)
            }
            1 -> {
                // Enchanted forest: layered canopy, trunks and fireflies.
                paint.color = Color.rgb(15, 65, 48)
                c.drawOval(-w*.35f,-h*.05f,w*.45f,h*.58f,paint)
                c.drawOval(w*.45f,-h*.08f,w*1.3f,h*.52f,paint)
                paint.color = Color.rgb(7, 43, 39)
                for (i in 0..7) {
                    val x = i*w/7f
                    c.drawRoundRect(RectF(x-13f,0f,x+13f,h*.82f),12f,12f,paint)
                    c.drawCircle(x,h*.18f,52f,paint)
                }
                paint.color = Color.argb(210, 255, 220, 95)
                for (i in 0..22) c.drawCircle(((i*131+29)%width).toFloat(), ((i*197+score/4)%height).toFloat(), 2.5f, paint)
            }
            2 -> {
                // Space: stars, planets and a glowing nebula.
                paint.color = Color.argb(75, 145, 70, 255)
                c.drawCircle(w*.72f,h*.34f,w*.42f,paint)
                paint.color = Color.rgb(93, 67, 160)
                c.drawCircle(w*.78f,h*.82f,w*.19f,paint)
                paint.color = Color.rgb(36, 91, 145)
                c.drawCircle(w*.10f,h*.60f,w*.24f,paint)
                paint.color = Color.argb(190, 255, 255, 255)
                for (i in 0..65) {
                    val x=((i*83+17)%width).toFloat()
                    val y=((i*149+score/5)%height).toFloat()
                    c.drawCircle(x,y,if(i%7==0) 3.2f else 1.5f,paint)
                }
            }
            3 -> {
                // Night city: moon and layered skyline.
                paint.color = Color.rgb(170, 197, 235)
                c.drawCircle(w*.78f,h*.18f,38f,paint)
                paint.color = Color.rgb(23, 39, 70)
                for (i in 0..8) {
                    val bw=w*(.10f+(i%3)*.025f)
                    val x=i*w/8f-bw/2
                    val bh=h*(.24f+(i%4)*.09f)
                    c.drawRect(x,h-bh,x+bw,h,paint)
                    paint.color = Color.rgb(255, 205, 105)
                    for (j in 0..4) c.drawRect(x+9f+j%2*13f,h-bh+18f+j*24f,x+15f+j%2*13f,h-bh+26f+j*24f,paint)
                    paint.color = Color.rgb(23, 39, 70)
                }
            }
            else -> {
                // Haunted world: moonlit castle, fog and dead trees.
                paint.color = Color.rgb(184, 185, 220)
                c.drawCircle(w*.76f,h*.20f,48f,paint)
                paint.color = Color.rgb(48, 43, 76)
                c.drawRect(w*.55f,h*.37f,w*.91f,h*.74f,paint)
                c.drawRect(w*.61f,h*.27f,w*.70f,h*.74f,paint)
                c.drawRect(w*.78f,h*.25f,w*.87f,h*.74f,paint)
                val tower = android.graphics.Path().apply {
                    moveTo(w*.59f,h*.27f); lineTo(w*.655f,h*.12f); lineTo(w*.72f,h*.27f); close()
                    moveTo(w*.76f,h*.25f); lineTo(w*.825f,h*.09f); lineTo(w*.89f,h*.25f); close()
                }
                c.drawPath(tower,paint)
                paint.color = Color.rgb(20, 19, 35)
                for (side in listOf(0f,w*.92f)) {
                    val x=if(side==0f) w*.08f else w*.96f
                    c.drawRect(x-7f,h*.36f,x+7f,h*.95f,paint)
                    c.drawLine(x,h*.55f,x-35f,h*.40f,paint)
                    c.drawLine(x,h*.62f,x+31f,h*.47f,paint)
                    c.drawLine(x-22f,h*.47f,x-43f,h*.31f,paint)
                    c.drawLine(x+20f,h*.51f,x+43f,h*.34f,paint)
                }
                paint.color = Color.argb(45, 190, 170, 220)
                c.drawRect(0f,h*.70f,w,h,paint)
            }
        }
        // Soft vignette at the bottom keeps platforms and the character readable.
        paint.color = Color.argb(35, 0, 0, 0)
        c.drawRect(0f,h*.78f,w,h,paint)
    }

    private fun drawGame(c: Canvas) {
        drawBackground(c)
        val names = arrayOf("МЕТЕЛЬ", "ЛЕС", "КОСМОС", "НОЧНОЙ ГОРОД", "ТЁМНЫЙ МИР")
        paint.color = Color.WHITE
        paint.textAlign = Paint.Align.LEFT
        paint.textSize = 24f
        c.drawText(names[world], 22f, 42f, paint)
        paint.textSize = 20f
        c.drawText("СЧЁТ  $score", 22f, 72f, paint)

        platforms.forEach { platform ->
            // Railway platforms: wooden sleepers beneath two steel rails.
            val sleeperStep = 25f
            var sx = platform.x - 2f
            while (sx < platform.x + platform.w) {
                paint.color = Color.rgb(91, 57, 37)
                c.drawRoundRect(
                    RectF(sx, platform.y + 3f, sx + 13f, platform.y + 19f),
                    3f, 3f, paint
                )
                paint.color = Color.rgb(151, 105, 68)
                c.drawRect(sx + 2f, platform.y + 5f, sx + 11f, platform.y + 7f, paint)
                sx += sleeperStep
            }

            // Steel rails with a bright upper edge and dark side.
            paint.color = Color.rgb(54, 66, 78)
            c.drawRoundRect(
                RectF(platform.x, platform.y, platform.x + platform.w, platform.y + 6f),
                3f, 3f, paint
            )
            c.drawRoundRect(
                RectF(platform.x, platform.y + 9f, platform.x + platform.w, platform.y + 15f),
                3f, 3f, paint
            )
            paint.color = if (platform.moving) Color.rgb(255, 205, 115) else Color.rgb(190, 211, 222)
            c.drawRect(platform.x + 3f, platform.y + 1f, platform.x + platform.w - 3f, platform.y + 2.5f, paint)
            c.drawRect(platform.x + 3f, platform.y + 10f, platform.x + platform.w - 3f, platform.y + 11.5f, paint)

            // Small rail clips over the sleepers.
            paint.color = Color.rgb(226, 169, 83)
            sx = platform.x + 7f
            while (sx < platform.x + platform.w - 4f) {
                c.drawRect(sx, platform.y - 1f, sx + 5f, platform.y + 3f, paint)
                c.drawRect(sx, platform.y + 8f, sx + 5f, platform.y + 12f, paint)
                sx += sleeperStep
            }
        }
        hazards.forEach {
            paint.color = Color.rgb(230, 75, 95)
            c.drawCircle(it.x, it.y, it.r, paint)
            paint.color = Color.WHITE
            c.drawCircle(it.x - 6, it.y - 3, 3f, paint)
            c.drawCircle(it.x + 6, it.y - 3, 3f, paint)
        }

        // Animated temporary cartoon Grisha. The artwork can be replaced later.
        val bob = kotlin.math.sin(animTime * 10f) * 2.5f
        val gx = playerX
        val gy = playerY + bob
        paint.color = Color.rgb(49, 65, 88)
        c.drawRoundRect(RectF(gx - 15f, gy + 9f, gx - 3f, gy + 27f), 5f, 5f, paint)
        c.drawRoundRect(RectF(gx + 3f, gy + 9f, gx + 15f, gy + 27f), 5f, 5f, paint)
        paint.color = Color.rgb(255, 213, 150)
        c.drawCircle(gx, gy, 22f, paint)
        paint.color = Color.rgb(35, 42, 57)
        c.drawCircle(gx - 7f, gy - 3f, 3f, paint)
        c.drawCircle(gx + 7f, gy - 3f, 3f, paint)
        paint.strokeWidth = 2.5f
        c.drawArc(RectF(gx - 6f, gy + 2f, gx + 6f, gy + 11f), 10f, 160f, false, paint)
        paint.color = Color.WHITE
        paint.textAlign = Paint.Align.CENTER
        paint.textSize = 13f
        c.drawText("ГРИША", gx, gy + 42f, paint)

        if (!started) {
            paint.color = Color.argb(190, 5, 10, 20)
            c.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
            paint.color = Color.WHITE
            paint.textAlign = Paint.Align.CENTER
            paint.textSize = 42f
            c.drawText("ГРИША JUMP", width / 2f, height * .38f, paint)
            paint.textSize = 19f
            c.drawText("Бесконечное приключение", width / 2f, height * .44f, paint)
            c.drawText("Рекорд: $best", width / 2f, height * .51f, paint)
            c.drawText("Коснись экрана, чтобы играть", width / 2f, height * .60f, paint)
        }

        if (gameOver) {
            paint.color = Color.argb(205, 5, 10, 20)
            c.drawRect(0f, 0f, width.toFloat(), height.toFloat(), paint)
            paint.color = Color.WHITE
            paint.textAlign = Paint.Align.CENTER
            paint.textSize = 32f
            c.drawText("ИГРА ОКОНЧЕНА", width / 2f, height * .43f, paint)
            paint.textSize = 20f
            c.drawText("Счёт: $score   Рекорд: $best", width / 2f, height * .49f, paint)
            paint.textSize = 17f
            c.drawText("Нажми, чтобы начать снова", width / 2f, height * .56f, paint)
        }
    }

    private fun canvasColor(canvas: Canvas, color: Int) = canvas.drawColor(color)

    override fun onTouchEvent(event: MotionEvent): Boolean {
        when (event.action) {
            MotionEvent.ACTION_DOWN, MotionEvent.ACTION_MOVE -> {
                if (!started || gameOver) {
                    reset(startGame = true)
                }
                touchX = event.x
                return true
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                touchX = -1f
                return true
            }
        }
        return true
    }
}
