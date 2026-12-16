package ru.hub.grishajump

import android.app.Activity
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.media.MediaPlayer
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

class MainActivity : Activity() {
    private var musicPlayer: MediaPlayer? = null
    @Suppress("DEPRECATION")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.decorView.systemUiVisibility = (View.SYSTEM_UI_FLAG_FULLSCREEN
                or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY)
        setContentView(GrishaRunner(this))
        setGameMusicEnabled(getSharedPreferences("grisha_jump", MODE_PRIVATE).getBoolean("music_enabled", true))
    }

    fun setGameMusicEnabled(enabled: Boolean) {
        if (!enabled) {
            musicPlayer?.pause()
            return
        }
        if (musicPlayer == null) {
            val trackId = resources.getIdentifier("grisha_theme", "raw", packageName)
            if (trackId != 0) {
                musicPlayer = MediaPlayer.create(this, trackId)?.apply {
                    isLooping = true
                    setVolume(0.55f, 0.55f)
                }
            }
        }
        musicPlayer?.let { if (!it.isPlaying) it.start() }
    }

    override fun onPause() {
        musicPlayer?.pause()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        musicPlayer?.let { if (!it.isPlaying) it.start() }
    }

    override fun onDestroy() {
        musicPlayer?.release()
        musicPlayer = null
        super.onDestroy()
    }
}

private data class Obstacle(var x: Float, val width: Float, val height: Float, val kind: Int)
private data class Coin(var x: Float, val y: Float, var taken: Boolean = false)
private data class RocketPack(var x: Float, val y: Float, var taken: Boolean = false)
private data class Dust(var x: Float, var y: Float, var vx: Float, var vy: Float, var life: Float)

private class GrishaRunner(context: Context) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
    private var best = prefs.getInt("best_score", 0)
    private var score = 0
    private var coins = 0
    private var started = false
    private var dead = false
    private var screen = 0
    private var soundEnabled = true
    private var rocketUntil = 0f
    private var nextRocketAt = 600
    private var nextRocketSpawnAt = 600
    private val rocketPacks = mutableListOf<RocketPack>()
    private var rocketFlash = 0f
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
    private val dust = mutableListOf<Dust>()
    private var wasGrounded = true
    private val gravity = 2350f
    private val jumpImpulse = -690f
    private val playerX = 76f
    private val playerW = 58f
    private val playerH = 84f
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
        screen = 1
        score = 0
        rocketUntil = 0f
        nextRocketAt = 600
        nextRocketSpawnAt = 600
        rocketPacks.clear()
        rocketFlash = 0f
        coins = 0
        speed = 360f
        distance = 0f
        worldTime = 0f
        jumpY = 0f
        jumpV = 0f
        grounded = true
        obstacles.clear()
        pickups.clear()
        rocketPacks.clear()
        var x = 490f
        repeat(3) {
            spawnObstacle(x)
            x += Random.nextInt(430, 520).toFloat()
        }
    }

    private fun spawnObstacle(x: Float) {
        // Every obstacle is deliberately inside the tested jump envelope.
        val kind = Random.nextInt(5)
        val w = when (kind) { 0 -> 42f; 1 -> 54f; 2 -> 66f; 3 -> 48f; else -> 58f }
        val h = when (kind) { 0 -> 48f; 1 -> 66f; 2 -> 70f; 3 -> 42f; else -> 56f }
        obstacles.add(Obstacle(x, w, h, kind))
        if (Random.nextFloat() < .72f) {
            pickups.add(Coin(x + w * .5f, groundY - h - Random.nextInt(55, 105)))
        }
        // At the fastest speed the minimum gap still leaves ample reaction time.

    }

    private fun update(dt: Float) {
        worldTime += dt
        speed = min(650f, 360f + score * .055f)
        if (score >= nextRocketSpawnAt) {
            rocketPacks.add(RocketPack(screenW + 260f, groundY - playerH / 2f))
            nextRocketSpawnAt += 600
        }
        if (worldTime < rocketUntil) speed = 980f
        rocketFlash = max(0f, rocketFlash - dt)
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
        if (grounded && !wasGrounded) repeat(9) {
            dust.add(Dust(playerX + Random.nextInt(8, 52), groundY - 5f,
                Random.nextFloat() * 110f - 85f, -Random.nextFloat() * 95f, .45f))
        }
        wasGrounded = grounded
        if (grounded && Random.nextFloat() < .32f) {
            dust.add(Dust(playerX + Random.nextInt(0, 50), groundY - 4f,
                -Random.nextFloat() * 75f, -Random.nextFloat() * 48f, .28f))
        }
        dust.forEach { it.x += it.vx * dt; it.y += it.vy * dt; it.vy += 190f * dt; it.life -= dt }
        dust.removeAll { it.life <= 0f }
        obstacles.forEach { it.x -= speed * dt }
        pickups.forEach { it.x -= speed * dt }\n        rocketPacks.forEach { it.x -= speed * dt }
        obstacles.removeAll { it.x + it.width < -20f }
        pickups.removeAll { it.x < -20f || it.taken }\n        rocketPacks.removeAll { it.x < -30f || it.taken }

        val lastObstacleX = obstacles.lastOrNull()?.x ?: -1000f
        if (lastObstacleX < screenW + 220f) {
            spawnObstacle(max(screenW + 220f, lastObstacleX + Random.nextInt(430, 540)))
        }

        val px1 = playerX + 12f
        val px2 = playerX + playerW - 9f
        val py1 = groundY - playerH + jumpY + 8f
        val py2 = groundY + jumpY - 4f
        for (o in obstacles) {
            if (worldTime < rocketUntil) continue
            val ox1 = o.x + 5f
            val ox2 = o.x + o.width - 5f
            val oy1 = groundY - o.height
            val oy2 = groundY
            if (px2 > ox1 && px1 < ox2 && py2 > oy1 + 4f && py1 < oy2) {
                finish()
                break
            }
        }
        for (pack in rocketPacks) {
            if (!pack.taken && kotlin.math.abs((playerX + playerW / 2f) - pack.x) < 38f &&
                kotlin.math.abs((groundY - playerH / 2f + jumpY) - pack.y) < 55f) {
                pack.taken = true
                rocketUntil = worldTime + 3f
                rocketFlash = 1f
                nextRocketAt = score + 600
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
        if (event.action != MotionEvent.ACTION_DOWN) return true
        val y = event.y / scale
        when (screen) {
            0 -> {
                if (y > screenH * .43f && y < screenH * .55f) start()
                else if (y >= screenH * .55f && y < screenH * .66f) screen = 2
                else if (y >= screenH * .66f && y < screenH * .78f) screen = 3
            }
            2 -> {
                if (y > screenH * .35f && y < screenH * .49f) {
                    val enabled = !prefs.getBoolean("music_enabled", true)
                    prefs.edit().putBoolean("music_enabled", enabled).apply()
                    (context as? MainActivity)?.setGameMusicEnabled(enabled)
                } else if (y > screenH * .49f && y < screenH * .63f) {
                    soundEnabled = !soundEnabled
                    prefs.edit().putBoolean("sound_enabled", soundEnabled).apply()
                } else screen = 0
            }
            3 -> screen = 0
            else -> if (dead) { screen = 0; started = false } else jump()
        }
        invalidate()
        return true
    }

    private fun color(c: Canvas, value: Int) { p.color = value; c.drawColor(value) }

    private fun drawScene(c: Canvas) {
        val h = screenH
        val g = groundY
        val phase = (score / 900) % 4
        val skyTop = intArrayOf(Color.rgb(29, 91, 145), Color.rgb(119, 62, 83),
            Color.rgb(7, 15, 37), Color.rgb(46, 105, 112))[phase]
        val skyBottom = intArrayOf(Color.rgb(161, 218, 237), Color.rgb(255, 174, 116),
            Color.rgb(51, 57, 91), Color.rgb(173, 194, 154))[phase]
        p.shader = android.graphics.LinearGradient(0f, 0f, 0f, g + 30f, skyTop, skyBottom, android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, screenW, h, p)
        p.shader = null

        // Atmospheric sun halo and soft layered clouds.
        val sunX = 326f
        val sunY = 112f
        p.shader = android.graphics.RadialGradient(sunX, sunY, 74f,
            intArrayOf(Color.argb(115, 255, 226, 165), Color.TRANSPARENT), null, android.graphics.Shader.TileMode.CLAMP)
        c.drawCircle(sunX, sunY, 74f, p)
        p.shader = null
        p.color = if (phase == 2) Color.rgb(228, 230, 239) else Color.rgb(255, 230, 170)
        c.drawCircle(sunX, sunY, 27f, p)
        val cloudOffset = (distance * .12f) % 500f
        for (i in 0..3) {
            val cx = (i * 145f - cloudOffset + 520f) % 520f - 45f
            p.color = Color.argb(if (phase == 2) 32 else 72, 245, 248, 255)
            c.drawOval(RectF(cx, 75f + (i % 2) * 42f, cx + 62f, 91f + (i % 2) * 42f), p)
            c.drawOval(RectF(cx + 18f, 66f + (i % 2) * 42f, cx + 83f, 91f + (i % 2) * 42f), p)
        }

        // Distant industrial skyline and container cranes, drifting at a slower parallax speed.
        val skylineOffset = (distance * .20f) % 460f
        for (i in 0..5) {
            val bx = i * 94f - skylineOffset
            val bh = 38f + (i % 3) * 17f
            p.color = intArrayOf(Color.rgb(58, 112, 133), Color.rgb(109, 77, 89),
                Color.rgb(21, 33, 59), Color.rgb(73, 111, 102))[phase]
            c.drawRect(bx, g - 150f - bh, bx + 66f, g - 150f, p)
            p.color = Color.argb(75, 235, 221, 193)
            for (window in 0..2) c.drawRect(bx + 9f + window * 18f, g - 140f - bh, bx + 16f + window * 18f, g - 132f - bh, p)
            p.color = Color.rgb(48, 65, 75)
            p.strokeWidth = 3f
            c.drawLine(bx + 42f, g - 150f - bh, bx + 42f, g - 230f - bh, p)
            c.drawLine(bx + 42f, g - 230f - bh, bx + 86f, g - 230f - bh, p)
            c.drawLine(bx + 86f, g - 230f - bh, bx + 86f, g - 190f - bh, p)
        }

        // Two layers of rolling hills create atmospheric depth.
        val farHill = android.graphics.Path().apply {
            moveTo(0f, g - 105f); cubicTo(90f, g - 205f, 145f, g - 45f, 245f, g - 135f)
            cubicTo(310f, g - 205f, 350f, g - 65f, 430f, g - 145f)
            lineTo(430f, g + 10f); lineTo(0f, g + 10f); close()
        }
        p.color = intArrayOf(Color.rgb(58, 125, 111), Color.rgb(131, 88, 91),
            Color.rgb(22, 38, 67), Color.rgb(68, 119, 101))[phase]
        c.drawPath(farHill, p)
        val nearHill = android.graphics.Path().apply {
            moveTo(0f, g - 48f); cubicTo(85f, g - 125f, 155f, g - 18f, 260f, g - 74f)
            cubicTo(330f, g - 120f, 370f, g - 42f, 430f, g - 88f)
            lineTo(430f, g + 5f); lineTo(0f, g + 5f); close()
        }
        p.color = intArrayOf(Color.rgb(42, 105, 81), Color.rgb(108, 70, 76),
            Color.rgb(17, 29, 51), Color.rgb(51, 97, 78))[phase]
        c.drawPath(nearHill, p)
        // Ballast, sleepers and polished steel rails with moving highlights.
        p.shader = android.graphics.LinearGradient(0f, g, 0f, h,
            Color.rgb(72, 72, 78), Color.rgb(24, 27, 34), android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, g, screenW, h, p)
        p.shader = null
        val offset = distance % 46f
        var sx = -offset
        while (sx < screenW + 46f) {
            p.color = Color.rgb(94, 65, 51)
            c.drawRoundRect(RectF(sx, g + 2f, sx + 27f, g + 31f), 4f, 4f, p)
            p.color = Color.rgb(158, 118, 85)
            c.drawRect(sx + 3f, g + 4f, sx + 23f, g + 8f, p)
            p.color = Color.argb(55, 8, 8, 12)
            c.drawRect(sx + 2f, g + 26f, sx + 26f, g + 32f, p)
            sx += 46f
        }
        p.shader = android.graphics.LinearGradient(0f, g + 1f, 0f, g + 11f,
            Color.rgb(229, 239, 242), Color.rgb(86, 102, 113), android.graphics.Shader.TileMode.CLAMP)
        c.drawRoundRect(RectF(0f, g + 3f, screenW, g + 9f), 2f, 2f, p)
        c.drawRoundRect(RectF(0f, g + 21f, screenW, g + 27f), 2f, 2f, p)
        p.shader = null
        p.color = Color.argb(90, 255, 255, 255)
        val glint = (distance * 1.7f) % (screenW + 120f) - 60f
        c.drawRect(glint, g + 4f, glint + 46f, g + 5.5f, p)

        // Soft dust particles trail behind Grisha and puff on landing.
        dust.forEach { particle ->
            p.color = Color.argb((particle.life.coerceIn(0f, .45f) / .45f * 95f).toInt(), 224, 213, 190)
            c.drawCircle(particle.x, particle.y, 1.5f + particle.life * 5f, p)
        }

        // Collectible golden bolts with a warm halo.
        pickups.forEach { coin ->
            if (!coin.taken) {
                val pulse = 13f + kotlin.math.sin(worldTime * 5f + coin.x) * 1.8f
                p.shader = android.graphics.RadialGradient(coin.x, coin.y, 25f,
                    intArrayOf(Color.argb(105, 255, 198, 43), Color.TRANSPARENT), null,
                    android.graphics.Shader.TileMode.CLAMP)
                c.drawCircle(coin.x, coin.y, 25f, p)
                p.shader = null
                p.color = Color.rgb(255, 210, 54)
                c.drawCircle(coin.x, coin.y, pulse, p)
                p.color = Color.rgb(255, 246, 180)
                c.drawCircle(coin.x - 3f, coin.y - 4f, 3f, p)
            }
        }
        rocketPacks.forEach { pack -> if (!pack.taken) drawRocketPack(c, pack) }
        rocketPacks.forEach { pack -> if (!pack.taken) drawRocketPack(c, pack) }
        obstacles.forEach { drawObstacle(c, it) }
        drawGrisha(c)
        if (screen == 1) {
            drawHud(c)
            if (worldTime < rocketUntil || rocketFlash > 0f) drawRocketBoost(c)
            if (dead) drawOverlay(c, "ГРИША СПОТКНУЛСЯ", "Очки: $score")
        } else if (screen == 0) drawMainMenu(c)
        else if (screen == 2) drawSettings(c)
        else if (screen == 3) drawCharacters(c)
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
            2 -> {
                p.color = Color.rgb(105, 65, 40)
                c.drawRoundRect(RectF(o.x, top + 18f, o.x + o.width, groundY), 5f, 5f, p)
                p.color = Color.rgb(242, 190, 90)
                c.drawRect(o.x - 4f, top + 15f, o.x + o.width + 4f, top + 23f, p)
                p.color = Color.rgb(75, 47, 33)
                c.drawRect(o.x + 9f, top + 32f, o.x + 16f, groundY - 8f, p)
                c.drawRect(o.x + o.width - 16f, top + 32f, o.x + o.width - 9f, groundY - 8f, p)
            }
            3 -> {
                p.color = Color.rgb(232, 174, 42)
                c.drawRoundRect(RectF(o.x, top, o.x + o.width, groundY), 8f, 8f, p)
                p.color = Color.rgb(38, 48, 59)
                c.drawRect(o.x + 7f, top + 9f, o.x + o.width - 7f, top + 16f, p)
                p.color = Color.WHITE
                c.drawCircle(o.x + o.width / 2f, top + 28f, 6f, p)
            }
            else -> {
                p.color = Color.rgb(70, 116, 135)
                c.drawRoundRect(RectF(o.x + 7f, top, o.x + o.width - 7f, groundY), 12f, 12f, p)
                p.color = Color.rgb(240, 197, 73)
                c.drawRect(o.x, top + 8f, o.x + o.width, top + 15f, p)
                p.color = Color.rgb(27, 38, 48)
                c.drawRect(o.x + 14f, top + 24f, o.x + o.width - 14f, top + 34f, p)
            }
        }
    }

    private fun drawGrisha(c: Canvas) {
        // Layered cartoon runner with articulated limbs, face details and cloth shading.
        val x = playerX
        val flyingNow = worldTime < rocketUntil\n        val bottom = groundY + jumpY - if (flyingNow) 220f else 0f
        val top = bottom - playerH
        val phase = worldTime * 15f
        val stride = if (grounded) kotlin.math.sin(phase) else 0.18f
        val bounce = if (grounded) kotlin.math.abs(kotlin.math.sin(phase * 2f)) * 2.2f else 0f

        val shadowScale = (1f - min(0.65f, -jumpY / 260f)).coerceAtLeast(.28f)
        p.color = Color.argb((92 * shadowScale).toInt(), 0, 0, 0)
        c.drawOval(RectF(x - 4f, groundY - 3f, x + 61f, groundY + 8f), p)

        val hipX = x + 31f
        val hipY = bottom - 30f + bounce
        val backKneeX = hipX - 10f + stride * 13f
        val backKneeY = bottom - 16f - kotlin.math.abs(stride) * 9f + bounce
        val backFootX = backKneeX - 10f - stride * 9f
        val backFootY = bottom - 4f + bounce
        p.strokeCap = Paint.Cap.ROUND
        p.strokeWidth = 12f
        p.color = Color.rgb(38, 48, 62)
        c.drawLine(hipX, hipY, backKneeX, backKneeY, p)
        c.drawLine(backKneeX, backKneeY, backFootX, backFootY, p)
        p.strokeWidth = 5f
        p.color = Color.rgb(224, 225, 222)
        c.drawLine(backFootX - 8f, backFootY + 1f, backFootX + 8f, backFootY + 1f, p)

        val frontKneeX = hipX + 8f - stride * 14f
        val frontKneeY = bottom - 14f + kotlin.math.abs(stride) * 8f + bounce
        val frontFootX = frontKneeX + 12f + stride * 10f
        val frontFootY = bottom - 3f + bounce
        p.strokeWidth = 13f
        p.color = Color.rgb(48, 57, 72)
        c.drawLine(hipX + 5f, hipY, frontKneeX, frontKneeY, p)
        c.drawLine(frontKneeX, frontKneeY, frontFootX, frontFootY, p)
        p.strokeWidth = 5f
        p.color = Color.rgb(238, 239, 234)
        c.drawLine(frontFootX - 8f, frontFootY + 1f, frontFootX + 9f, frontFootY + 1f, p)

        // Backpack.
        p.color = Color.rgb(47, 54, 60)
        c.drawRoundRect(RectF(x + 2f, top + 31f + bounce, x + 19f, top + 66f + bounce), 7f, 7f, p)
        p.color = Color.rgb(112, 82, 57)
        c.drawRoundRect(RectF(x + 5f, top + 37f + bounce, x + 16f, top + 43f + bounce), 3f, 3f, p)

        // Red hoodie with layered highlights and seams.
        p.color = Color.rgb(133, 34, 39)
        c.drawRoundRect(RectF(x + 13f, top + 27f + bounce, x + 53f, bottom - 23f + bounce), 13f, 13f, p)
        p.color = Color.rgb(183, 51, 48)
        c.drawRoundRect(RectF(x + 17f, top + 29f + bounce, x + 28f, bottom - 27f + bounce), 7f, 7f, p)
        p.color = Color.rgb(83, 27, 34)
        p.strokeWidth = 2f
        c.drawLine(x + 34f, top + 36f + bounce, x + 35f, bottom - 27f + bounce, p)
        p.color = Color.rgb(229, 119, 89)
        c.drawLine(x + 19f, top + 49f + bounce, x + 29f, top + 53f + bounce, p)
        c.drawLine(x + 38f, top + 61f + bounce, x + 48f, top + 57f + bounce, p)

        // Swinging arms.
        p.strokeWidth = 10f
        p.color = Color.rgb(116, 31, 37)
        c.drawLine(x + 18f, top + 38f + bounce, x + 9f - stride * 7f, top + 53f + bounce, p)
        c.drawLine(x + 47f, top + 38f + bounce, x + 56f + stride * 7f, top + 49f + bounce, p)
        p.color = Color.rgb(235, 169, 126)
        c.drawCircle(x + 9f - stride * 7f, top + 55f + bounce, 6f, p)
        c.drawCircle(x + 56f + stride * 7f, top + 51f + bounce, 6f, p)

        // Neck, face, beard, ears and winter beanie.
        p.color = Color.rgb(224, 157, 119)
        c.drawRoundRect(RectF(x + 27f, top + 18f + bounce, x + 42f, top + 36f + bounce), 5f, 5f, p)
        p.color = Color.rgb(238, 181, 142)
        c.drawOval(RectF(x + 17f, top + 1f + bounce, x + 53f, top + 43f + bounce), p)
        p.color = Color.rgb(79, 48, 39)
        c.drawOval(RectF(x + 18f, top + 19f + bounce, x + 52f, top + 45f + bounce), p)
        p.color = Color.rgb(248, 202, 164)
        c.drawOval(RectF(x + 20f, top + 4f + bounce, x + 49f, top + 30f + bounce), p)
        p.color = Color.rgb(83, 53, 44)
        c.drawCircle(x + 29f, top + 17f + bounce, 2.1f, p)
        c.drawCircle(x + 43f, top + 17f + bounce, 2.1f, p)
        p.color = Color.rgb(255, 232, 209)
        c.drawCircle(x + 29.5f, top + 16f + bounce, .8f, p)
        c.drawCircle(x + 43.5f, top + 16f + bounce, .8f, p)
        p.color = Color.rgb(193, 119, 89)
        c.drawOval(RectF(x + 34f, top + 19f + bounce, x + 39f, top + 25f + bounce), p)
        p.color = Color.rgb(57, 37, 33)
        c.drawRoundRect(RectF(x + 23f, top - 4f + bounce, x + 48f, top + 13f + bounce), 8f, 8f, p)
        p.color = Color.rgb(91, 61, 48)
        c.drawRect(x + 22f, top + 7f + bounce, x + 49f, top + 11f + bounce, p)
        p.color = Color.rgb(142, 99, 75)
        c.drawLine(x + 26f, top + 1f + bounce, x + 43f, top + 1f + bounce, p)
        p.color = Color.WHITE
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        p.textSize = 8.5f
        p.textAlign = Paint.Align.CENTER
        c.drawText("ПТТ", x + 36f, top + 8.5f + bounce, p)
        p.textAlign = Paint.Align.LEFT

        p.color = Color.argb(110, 255, 230, 190)
        c.drawCircle(x - 8f - (worldTime * 29f % 18f), bottom - 8f, 2f, p)
        c.drawCircle(x - 15f - (worldTime * 37f % 22f), bottom - 14f, 1.4f, p)
    }

    private fun drawMenuPanel(c: Canvas, title: String, subtitle: String) {
        p.shader = android.graphics.LinearGradient(0f, 0f, 0f, screenH,
            Color.rgb(7, 18, 38), Color.rgb(24, 49, 77), android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, screenW, screenH, p)
        p.shader = null
        p.color = Color.argb(35, 255, 255, 255)
        c.drawCircle(320f, 120f, 100f, p)
        p.color = Color.rgb(255, 203, 70)
        p.textAlign = Paint.Align.CENTER
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        p.textSize = 31f
        c.drawText(title, 200f, screenH * .19f, p)
        p.color = Color.rgb(218, 231, 244)
        p.textSize = 14f
        c.drawText(subtitle, 200f, screenH * .235f, p)
        p.textAlign = Paint.Align.LEFT
    }

    private fun drawMenuButton(c: Canvas, label: String, y: Float, active: Boolean = false) {
        p.color = if (active) Color.rgb(213, 54, 53) else Color.rgb(40, 82, 125)
        c.drawRoundRect(RectF(62f, y, 338f, y + 54f), 18f, 18f, p)
        p.color = Color.WHITE
        p.textAlign = Paint.Align.CENTER
        p.typeface = android.graphics.Typeface.create("sans-serif-bold", android.graphics.Typeface.BOLD)
        p.textSize = 19f
        c.drawText(label, 200f, y + 35f, p)
        p.textAlign = Paint.Align.LEFT
    }

    private fun drawMainMenu(c: Canvas) {
        drawMenuPanel(c, "ГРИША ДЖАМП", "ЗАРАБОТАЙ СВОЮ ЗАРПЛАТУ!")
        p.color = Color.rgb(255, 219, 116)
        p.textAlign = Paint.Align.CENTER
        p.textSize = 15f
        c.drawText("Набери максимум очков, чтобы получить ЗП", 200f, screenH * .34f, p)
        c.drawText("5000 ОЧКОВ = НА УТЗ БОЛЬШЕ НИ НОГОЙ 😂", 200f, screenH * .385f, p)
        p.textAlign = Paint.Align.LEFT
        drawMenuButton(c, "ИГРАТЬ", screenH * .44f, true)
        drawMenuButton(c, "НАСТРОЙКИ", screenH * .55f)
        drawMenuButton(c, "ПЕРСОНАЖИ", screenH * .66f)
        p.color = Color.rgb(194, 212, 229)
        p.textAlign = Paint.Align.CENTER
        p.textSize = 13f
        c.drawText("РЕКОРД: $best", 200f, screenH * .83f, p)
        p.textAlign = Paint.Align.LEFT
    }

    private fun drawSettings(c: Canvas) {
        drawMenuPanel(c, "НАСТРОЙКИ", "НАСТРОЙ ИГРУ ПОД СЕБЯ")
        val music = prefs.getBoolean("music_enabled", true)
        drawMenuButton(c, if (music) "МУЗЫКА: ВКЛ" else "МУЗЫКА: ВЫКЛ", screenH * .36f, music)
        drawMenuButton(c, if (soundEnabled) "ЗВУК: ВКЛ" else "ЗВУК: ВЫКЛ", screenH * .49f, soundEnabled)
        drawMenuButton(c, "НАЗАД", screenH * .66f)
    }

    private fun drawCharacters(c: Canvas) {
        drawMenuPanel(c, "ПЕРСОНАЖИ", "ВЫБЕРИ, КТО ПОБЕЖИТ ЗА ПРЕМИЕЙ")
        drawMenuButton(c, "ГРИША  ✓", screenH * .48f, true)
        drawMenuButton(c, "НАЗАД", screenH * .62f)
    }

    private fun drawRocketPack(c: Canvas, pack: RocketPack) {
        val x = pack.x
        val y = pack.y
        val pulse = 1f + kotlin.math.sin(worldTime * 6f) * .08f
        p.shader = android.graphics.RadialGradient(x, y, 34f,
            intArrayOf(Color.argb(135, 255, 174, 48), Color.TRANSPARENT), null,
            android.graphics.Shader.TileMode.CLAMP)
        c.drawCircle(x, y, 34f, p)
        p.shader = null
        c.save()
        c.scale(pulse, pulse, x, y)
        p.color = Color.rgb(47, 63, 83)
        c.drawRoundRect(RectF(x - 18f, y - 22f, x + 18f, y + 23f), 9f, 9f, p)
        p.color = Color.rgb(229, 139, 43)
        c.drawRoundRect(RectF(x - 14f, y - 17f, x + 14f, y + 12f), 6f, 6f, p)
        p.color = Color.rgb(255, 215, 91)
        c.drawRoundRect(RectF(x - 10f, y - 12f, x + 10f, y - 5f), 3f, 3f, p)
        p.color = Color.rgb(34, 48, 65)
        c.drawRoundRect(RectF(x - 23f, y - 13f, x - 16f, y + 14f), 3f, 3f, p)
        c.drawRoundRect(RectF(x + 16f, y - 13f, x + 23f, y + 14f), 3f, 3f, p)
        c.restore()
    }

    private fun drawRocketPack(c: Canvas, pack: RocketPack) {
        val x = pack.x
        val y = pack.y
        p.color = Color.rgb(45, 59, 78)
        c.drawRoundRect(RectF(x - 19f, y - 24f, x + 19f, y + 24f), 9f, 9f, p)
        p.color = Color.rgb(229, 139, 43)
        c.drawRoundRect(RectF(x - 14f, y - 18f, x + 14f, y + 13f), 6f, 6f, p)
        p.color = Color.rgb(255, 215, 91)
        c.drawRoundRect(RectF(x - 10f, y - 12f, x + 10f, y - 5f), 3f, 3f, p)
        p.color = Color.rgb(255, 105, 34)
        c.drawRect(x - 8f, y + 22f, x - 2f, y + 31f, p)
        c.drawRect(x + 2f, y + 22f, x + 8f, y + 31f, p)
    }

    private fun drawRocketBoost(c: Canvas) {
        p.color = Color.argb((rocketFlash * 210f).toInt(), 255, 112, 37)
        c.drawRoundRect(RectF(95f, 95f, 305f, 145f), 22f, 22f, p)
        p.color = Color.WHITE
        p.textAlign = Paint.Align.CENTER
        p.textSize = 18f
        p.typeface = android.graphics.Typeface.create("sans-serif-black", android.graphics.Typeface.BOLD)
        c.drawText("РАКЕТНЫЙ РЮКЗАК! ПОЛЁТ!", 200f, 126f, p)
        p.textAlign = Paint.Align.LEFT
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
