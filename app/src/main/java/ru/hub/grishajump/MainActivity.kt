package ru.hub.grishajump

import android.app.Activity
import android.content.Context
import android.os.Bundle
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
        setContentView(GameView(this))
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

    private fun drawGame(c: Canvas) {
        val skies = intArrayOf(
            Color.rgb(22, 43, 69), Color.rgb(24, 56, 48), Color.rgb(20, 22, 57),
            Color.rgb(48, 34, 54), Color.rgb(18, 24, 32)
        )
        canvasColor(c, skies[world])
        paint.color = Color.argb(38, 255, 255, 255)
        for (i in 0..18) c.drawCircle((i * 83f + score % 83), (i * 137f + score % 137), 2.5f, paint)

        val names = arrayOf("МЕТЕЛЬ", "ЛЕС", "КОСМОС", "НОЧНОЙ ГОРОД", "ТЁМНЫЙ МИР")
        paint.color = Color.WHITE
        paint.textAlign = Paint.Align.LEFT
        paint.textSize = 24f
        c.drawText(names[world], 22f, 42f, paint)
        paint.textSize = 20f
        c.drawText("СЧЁТ  $score", 22f, 72f, paint)

        platforms.forEach {
            paint.color = if (it.moving) Color.rgb(255, 190, 75) else Color.rgb(94, 205, 190)
            c.drawRoundRect(RectF(it.x, it.y, it.x + it.w, it.y + 13f), 7f, 7f, paint)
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
