package ru.hub.grishajump

import android.app.Activity
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

class MainActivity : Activity() {
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN
                or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)
        setContentView(GrishaRunner(this))
    }
}

private data class Obstacle(var x: Float, val width: Float, val height: Float, val kind: Int)
private data class Coin(var x: Float, val y: Float, var taken: Boolean = false)

private class GrishaRunner(context: Context) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
    private var best = prefs.getInt("best_score", 0)
    private var score = 0
    private var coins = 0
    private var started = false
    private var dead = false
    private var grounded = true
    private var jumpY = 0f
    private var jumpV = 0f
    private var speed = 360f
    private var distance = 0f
    private var worldTime = 0f
    private var lastFrame = System.nanoTime()
    private var screenW = 400f
    private var screenH = 800f
    private var scale = 1f
    private val obstacles = mutableListOf<Obstacle>()
    private val pickups = mutableListOf<Coin>()
    private val gravity = 2100f
    private val jumpImpulse = -930f
    private val playerX = 82f
    private val playerW = 42f
    private val playerH = 62f
    private val groundY get() = screenH * .78f

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (width <= 0 || height <= 0) return
        scale = width / 400f
        screenW = 400f
        screenH = height / scale
        val now = System.nanoTime()
        val dt = ((now - lastFrame) / 1_000_000_000f).coerceIn(0f, .033f)
        lastFrame = now
        if (started && !dead) update(dt)
        canvas.save()
        canvas.scale(scale, scale)
        drawScene(canvas)
        canvas.restore()
        postInvalidateOnAnimation()
    }

    private fun start() {
        started = true
        dead = false
        score = 0
        coins = 0
        speed = 360f
        distance = 0f
        worldTime = 0f
        jumpY = 0f
        jumpV = 0f
        grounded = true
        obstacles.clear()
        pickups.clear()
        var x = 490f
        repeat(3) {
            spawnObstacle(x)
            x += Random.nextInt(285, 345).toFloat()
        }
    }

    private fun spawnObstacle(x: Float) {
        // Every obstacle is deliberately inside the tested jump envelope.
        val kind = Random.nextInt(3)
        val w = when (kind) { 0 -> 42f; 1 -> 54f; else -> 66f }
        val h = when (kind) { 0 -> 48f; 1 -> 66f; else -> 78f }
        obstacles.add(Obstacle(x, w, h, kind))
        if (Random.nextFloat() < .72f) {
            pickups.add(Coin(x + w * .5f, groundY - h - Random.nextInt(55, 105)))
        }
        // At the fastest speed the minimum gap still leaves ample reaction time.

    }

    private fun update(dt: Float) {
        worldTime += dt
        speed = min(650f, 360f + score * .055f)
        distance += speed * dt
        score = (distance / 12f).toInt() + coins * 50
        if (jumpV != 0f || !grounded) {
            jumpV += gravity * dt
            jumpY += jumpV * dt
            if (jumpY >= 0f) {
                jumpY = 0f
                jumpV = 0f
                grounded = true
            }
        }
        obstacles.forEach { it.x -= speed * dt }
        pickups.forEach { it.x -= speed * dt }
        obstacles.removeAll { it.x + it.width < -20f }
        pickups.removeAll { it.x < -20f || it.taken }

        val lastObstacleX = obstacles.lastOrNull()?.x ?: -1000f
        if (lastObstacleX < screenW + 130f) {
            spawnObstacle(max(screenW + 130f, lastObstacleX + Random.nextInt(285, 355)))
        }

        val px1 = playerX + 8f
        val px2 = playerX + playerW - 7f
        val py1 = groundY - playerH + jumpY + 5f
        val py2 = groundY + jumpY - 2f
        for (o in obstacles) {
            val ox1 = o.x + 5f
            val ox2 = o.x + o.width - 5f
            val oy1 = groundY - o.height
            val oy2 = groundY
            if (px2 > ox1 && px1 < ox2 && py2 > oy1 + 4f && py1 < oy2) {
                finish()
                break
            }
        }
        for (coin in pickups) {
            if (!coin.taken && kotlin.math.abs((playerX + playerW / 2f) - coin.x) < 34f &&
                kotlin.math.abs((groundY - playerH / 2f + jumpY) - coin.y) < 42f) {
                coin.taken = true
                coins++
            }
        }
    }

    private fun finish() {
        dead = true
        if (score > best) {
            best = score
            prefs.edit().putInt("best_score", best).apply()
        }
    }

    private fun jump() {
        if (!started || dead) {
            start()
            return
        }
        if (grounded) {
            grounded = false
            jumpV = jumpImpulse
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) {
            jump()
            return true
        }
        return true
    }

    private fun color(c: Canvas, value: Int) { p.color = value; c.drawColor(value) }

    private fun drawScene(c: Canvas) {
        val h = screenH
        val g = groundY
        val phase = (score / 900) % 4
        val skies = intArrayOf(Color.rgb(112, 190, 235), Color.rgb(250, 166, 112),
            Color.rgb(25, 38, 77), Color.rgb(108, 157, 145))
        color(c, skies[phase])
        // Sun / moon and distant scenery.
        p.color = if (phase == 2) Color.rgb(235, 232, 205) else Color.rgb(255, 224, 120)
        c.drawCircle(328f, 105f, 34f, p)
        p.color = intArrayOf(Color.rgb(81, 157, 112), Color.rgb(150, 103, 95),
            Color.rgb(35, 54, 91), Color.rgb(68, 123, 108))[phase]
        val hill = android.graphics.Path().apply {
            moveTo(0f, g - 105f); cubicTo(90f, g - 205f, 145f, g - 45f, 245f, g - 135f)
            cubicTo(310f, g - 205f, 350f, g - 65f, 430f, g - 145f)
            lineTo(430f, g + 10f); lineTo(0f, g + 10f); close()
        }
        c.drawPath(hill, p)
        // Track bed.
        p.color = Color.rgb(66, 59, 54)
        c.drawRect(0f, g, screenW, h, p)
        p.color = Color.rgb(117, 91, 67)
        c.drawRect(0f, g + 9f, screenW, g + 25f, p)
        val offset = (distance % 46f)
        var sx = -offset
        while (sx < screenW + 46f) {
            p.color = Color.rgb(112, 75, 48)
            c.drawRoundRect(RectF(sx, g + 2f, sx + 25f, g + 29f), 4f, 4f, p)
            p.color = Color.rgb(157, 113, 75)
            c.drawRect(sx + 3f, g + 4f, sx + 21f, g + 8f, p)
            sx += 46f
        }
        p.color = Color.rgb(195, 205, 211)
        c.drawRect(0f, g + 3f, screenW, g + 8f, p)
        c.drawRect(0f, g + 20f, screenW, g + 25f, p)

        // Collectible golden bolts.
        pickups.forEach { coin ->
            if (!coin.taken) {
                p.color = Color.rgb(255, 210, 54)
                c.drawCircle(coin.x, coin.y, 12f, p)
                p.color = Color.rgb(255, 246, 180)
                c.drawCircle(coin.x - 3f, coin.y - 4f, 3f, p)
            }
        }
        obstacles.forEach { drawObstacle(c, it) }
        drawGrisha(c)
        drawHud(c)
        if (!started) drawOverlay(c, "ГРИША ДЖАМП", "Тапни, чтобы начать бег")
        if (dead) drawOverlay(c, "УПС! ГРИША СПОТКНУЛСЯ", "Тапни, чтобы попробовать ещё раз")
    }

    private fun drawObstacle(c: Canvas, o: Obstacle) {
        val top = groundY - o.height
        when (o.kind) {
            0 -> {
                p.color = Color.rgb(168, 91, 43)
                c.drawRoundRect(RectF(o.x, top, o.x + o.width, groundY), 7f, 7f, p)
                p.color = Color.rgb(222, 154, 89)
                c.drawRect(o.x + 5f, top + 8f, o.x + o.width - 5f, top + 14f, p)
                p.color = Color.rgb(105, 54, 31)
                c.drawCircle(o.x + 10f, top + 24f, 3f, p)
                c.drawCircle(o.x + o.width - 10f, top + 24f, 3f, p)
            }
            1 -> {
                p.color = Color.rgb(60, 67, 76)
                c.drawRoundRect(RectF(o.x + 7f, top + 12f, o.x + o.width - 7f, groundY), 8f, 8f, p)
                p.color = Color.rgb(232, 91, 67)
                c.drawRoundRect(RectF(o.x, top, o.x + o.width, top + 19f), 8f, 8f, p)
                p.color = Color.WHITE
                c.drawCircle(o.x + 19f, top + 29f, 4f, p)
                c.drawCircle(o.x + o.width - 19f, top + 29f, 4f, p)
            }
            else -> {
                p.color = Color.rgb(105, 65, 40)
                c.drawRoundRect(RectF(o.x, top + 18f, o.x + o.width, groundY), 5f, 5f, p)
                p.color = Color.rgb(242, 190, 90)
                c.drawRect(o.x - 4f, top + 15f, o.x + o.width + 4f, top + 23f, p)
                p.color = Color.rgb(75, 47, 33)
                c.drawRect(o.x + 9f, top + 32f, o.x + 16f, groundY - 8f, p)
                c.drawRect(o.x + o.width - 16f, top + 32f, o.x + o.width - 9f, groundY - 8f, p)
            }
        }
    }

    private fun drawGrisha(c: Canvas) {
        val x = playerX
        val bottom = groundY + jumpY
        val top = bottom - playerH
        val run = if (grounded) kotlin.math.sin(worldTime * 18f) * 7f else -5f
        // Shadow.
        p.color = Color.argb(if (grounded) 90 else 35, 0, 0, 0)
        c.drawOval(RectF(x - 1f, groundY - 4f, x + 47f, groundY + 5f), p)
        // Legs and trainers.
        p.strokeWidth = 8f
        p.strokeCap = Paint.Cap.ROUND
        p.color = Color.rgb(35, 48, 69)
        c.drawLine(x + 14f, bottom - 19f, x + 12f + run, bottom - 2f, p)
        c.drawLine(x + 31f, bottom - 19f, x + 32f - run, bottom - 2f, p)
        p.color = Color.rgb(238, 238, 240)
        c.drawLine(x + 7f + run, bottom - 2f, x + 17f + run, bottom - 2f, p)
        c.drawLine(x + 27f - run, bottom - 2f, x + 38f - run, bottom - 2f, p)
        // Body, arms and head.
        p.color = Color.rgb(35, 102, 190)
        c.drawRoundRect(RectF(x + 5f, top + 27f, x + 39f, bottom - 17f), 11f, 11f, p)
        p.color = Color.rgb(255, 190, 139)
        c.drawCircle(x + 22f, top + 17f, 17f, p)
        p.color = Color.rgb(92, 48, 30)
        c.drawArc(RectF(x + 5f, top - 1f, x + 39f, top + 22f), 180f, 180f, false, p)
        p.color = Color.rgb(40, 35, 33)
        c.drawCircle(x + 16f, top + 17f, 2f, p)
        c.drawCircle(x + 28f, top + 17f, 2f, p)
        p.style = Paint.Style.STROKE
        p.strokeWidth = 1.8f
        c.drawArc(RectF(x + 17f, top + 21f, x + 27f, top + 28f), 10f, 160f, false, p)
        p.style = Paint.Style.FILL
        p.color = Color.rgb(255, 190, 139)
        c.drawLine(x + 8f, top + 34f, x + 1f, top + 44f, p)
        c.drawLine(x + 36f, top + 34f, x + 44f, top + 41f, p)
    }

    private fun drawHud(c: Canvas) {
        p.color = Color.argb(150, 8, 20, 35)
        c.drawRoundRect(RectF(14f, 15f, 190f, 78f), 16f, 16f, p)
        p.color = Color.WHITE
        p.textSize = 21f
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        c.drawText("СЧЁТ  $score", 27f, 43f, p)
        p.textSize = 14f
        p.typeface = android.graphics.Typeface.DEFAULT_BOLD
        c.drawText("РЕКОРД  $best     ★ $coins", 27f, 65f, p)
        p.color = Color.argb(180, 8, 20, 35)
        c.drawRoundRect(RectF(285f, 17f, 385f, 54f), 18f, 18f, p)
        p.color = Color.WHITE
        p.textSize = 13f
        c.drawText("ТАП = ПРЫЖОК", 295f, 40f, p)
    }

    private fun drawOverlay(c: Canvas, title: String, subtitle: String) {
        p.color = Color.argb(190, 5, 12, 24)
        c.drawRect(0f, 0f, screenW, screenH, p)
        p.color = Color.rgb(255, 211, 85)
        c.drawRoundRect(RectF(26f, screenH * .31f, 374f, screenH * .61f), 26f, 26f, p)
        p.color = Color.rgb(35, 39, 51)
        p.textAlign = Paint.Align.CENTER
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        p.textSize = if (title.length > 18) 22f else 30f
        c.drawText(title, 200f, screenH * .405f, p)
        p.textSize = 17f
        p.typeface = android.graphics.Typeface.DEFAULT_BOLD
        c.drawText(subtitle, 200f, screenH * .465f, p)
        p.color = Color.rgb(35, 102, 190)
        c.drawRoundRect(RectF(105f, screenH * .51f, 295f, screenH * .575f), 22f, 22f, p)
        p.color = Color.WHITE
        p.textSize = 18f
        c.drawText(if (dead) "ЕЩЁ РАЗ" else "ПОЕХАЛИ!", 200f, screenH * .552f, p)
        p.textAlign = Paint.Align.LEFT
    }
}
