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
        setContentView(MenuView(this, { map -> startRun(map) }, { showShop() }))
    }

    private fun startRun(map: Int) {
        setContentView(SideRunnerView(this, map) { showMenu() })
    }

    private fun showShop() {
        setContentView(ShopView(this) { showMenu() })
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

private class MenuView(context: Context, private val onPlay: (Int) -> Unit, private val onShop: () -> Unit) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val play = RectF()
    private val shop = RectF()
    private val mapCards = Array(3) { RectF() }
    private val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
    private var selectedMap = prefs.getInt("selected_map", 0).coerceIn(0, 2)
    private val mapNames = arrayOf("УЛИЦА", "ЗАВОД", "ЖЕЛЕЗНАЯ ДОРОГА")
    private val mapSubtitles = arrayOf("Городские препятствия", "Промышленная зона", "Рельсы и вагоны")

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
        p.textSize = h*.105f
        c.drawText("GRISHAJUMP", w * .5f, h * .20f, p)
        p.typeface = android.graphics.Typeface.DEFAULT
        p.textSize = h*.035f
        p.color = Color.rgb(205, 220, 244)
        c.drawText("ВЫБЕРИ МИР ДЛЯ ЗАБЕГА", w * .5f, h * .29f, p)
        val gap=w*.018f
        val cardW=(w*.78f-gap*2)/3f
        val cardY=h*.39f
        val cardH=h*.22f
        for(i in 0..2) {
            val left=w*.11f+i*(cardW+gap)
            mapCards[i].set(left,cardY,left+cardW,cardY+cardH)
            p.color=when(i) { 0 -> Color.rgb(43,83,115); 1 -> Color.rgb(75,73,68); else -> Color.rgb(54,65,84) }
            c.drawRoundRect(mapCards[i],18f,18f,p)
            p.color=when(i) { 0 -> Color.rgb(105,166,205); 1 -> Color.rgb(207,133,66); else -> Color.rgb(173,190,204) }
            when(i) {
                0 -> {
                    c.drawRect(left+cardW*.12f,cardY+cardH*.30f,left+cardW*.30f,cardY+cardH*.75f,p)
                    c.drawRect(left+cardW*.38f,cardY+cardH*.16f,left+cardW*.58f,cardY+cardH*.75f,p)
                    c.drawRect(left+cardW*.68f,cardY+cardH*.38f,left+cardW*.86f,cardY+cardH*.75f,p)
                }
                1 -> {
                    c.drawRect(left+cardW*.18f,cardY+cardH*.30f,left+cardW*.38f,cardY+cardH*.75f,p)
                    c.drawRect(left+cardW*.48f,cardY+cardH*.18f,left+cardW*.56f,cardY+cardH*.75f,p)
                    c.drawRect(left+cardW*.70f,cardY+cardH*.38f,left+cardW*.80f,cardY+cardH*.75f,p)
                    c.drawRect(left+cardW*.50f,cardY+cardH*.16f,left+cardW*.54f,cardY+cardH*.05f,p)
                }
                else -> {
                    c.drawRect(left+cardW*.10f,cardY+cardH*.55f,left+cardW*.90f,cardY+cardH*.62f,p)
                    c.drawRect(left+cardW*.10f,cardY+cardH*.72f,left+cardW*.90f,cardY+cardH*.79f,p)
                    for(k in 0..5) c.drawRect(left+cardW*(.12f+k*.14f),cardY+cardH*.50f,left+cardW*(.16f+k*.14f),cardY+cardH*.84f,p)
                }
            }
            p.color=Color.WHITE
            p.textSize=h*.032f
            p.typeface=android.graphics.Typeface.DEFAULT_BOLD
            c.drawText(mapNames[i],mapCards[i].centerX(),cardY+cardH*.94f,p)
            if(i==selectedMap) {
                p.color=Color.rgb(255,190,72)
                p.style=Paint.Style.STROKE; p.strokeWidth=5f
                c.drawRoundRect(mapCards[i],18f,18f,p)
                p.style=Paint.Style.FILL
            }
        }
        p.color=Color.rgb(195,211,235)
        p.textSize=h*.025f
        p.typeface=android.graphics.Typeface.DEFAULT
        c.drawText(mapSubtitles[selectedMap],w*.5f,h*.68f,p)
        play.set(w*.36f,h*.74f,w*.64f,h*.90f)
        p.color=Color.rgb(255,183,64)
        c.drawRoundRect(play,22f,22f,p)
        p.color=Color.rgb(38,35,53)
        p.textSize=h*.043f
        p.typeface=android.graphics.Typeface.DEFAULT_BOLD
        c.drawText("ИГРАТЬ",w*.5f,h*.845f,p)
        shop.set(w*.36f,h*.635f,w*.64f,h*.715f)
        p.color=Color.rgb(83,111,164)
        c.drawRoundRect(shop,18f,18f,p)
        p.color=Color.WHITE
        p.textSize=h*.031f
        p.typeface=android.graphics.Typeface.DEFAULT_BOLD
        c.drawText("УЛУЧШЕНИЯ",w*.5f,h*.687f,p)
        p.color=Color.argb(190,255,255,255)
        p.textSize=h*.018f
        p.typeface=android.graphics.Typeface.DEFAULT
        c.drawText("ANDROID • TOUCH CONTROL",w*.5f,h*.96f,p)
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if(event.action==MotionEvent.ACTION_UP) {
            for(i in 0..2) if(mapCards[i].contains(event.x,event.y)) {
                selectedMap=i
                prefs.edit().putInt("selected_map",selectedMap).apply()
                invalidate()
                return true
            }
            if(play.contains(event.x,event.y)) { onPlay(selectedMap); return true }
            if(shop.contains(event.x,event.y)) { onShop(); return true }
        }
        return true
    }
}
private class ShopView(context: Context, private val onBack: () -> Unit) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
    private val rows = Array(3) { RectF() }
    private val back = RectF()
    private var message = ""
    private val titles = arrayOf("СИЛА ПРЫЖКА", "ВРЕМЯ РАНЦА", "МНОЖИТЕЛЬ МОНЕТ")
    private val descriptions = arrayOf("Выше прыжок и больше времени в воздухе", "Дольше полёт на реактивном ранце", "Больше монет за каждый подбор")
    private val baseCosts = intArrayOf(100, 120, 150)
    private fun level(i: Int) = prefs.getInt("upgrade_$i", 0).coerceIn(0, 10)
    private fun cost(i: Int) = baseCosts[i] * (level(i) + 1)
    override fun onDraw(c: Canvas) {
        super.onDraw(c)
        val w=width.toFloat(); val h=height.toFloat()
        p.shader=android.graphics.LinearGradient(0f,0f,w,h,Color.rgb(13,37,66),Color.rgb(49,27,67),android.graphics.Shader.TileMode.CLAMP)
        c.drawRect(0f,0f,w,h,p); p.shader=null
        p.color=Color.WHITE; p.textAlign=Paint.Align.CENTER
        p.typeface=android.graphics.Typeface.DEFAULT_BOLD; p.textSize=h*.075f
        c.drawText("МАГАЗИН УЛУЧШЕНИЙ",w*.5f,h*.15f,p)
        p.textSize=h*.035f; p.color=Color.rgb(255,205,100)
        c.drawText("БАЛАНС: "+prefs.getInt("coins",0)+" МОНЕТ",w*.5f,h*.23f,p)
        for(i in 0..2) {
            val top=h*(.30f+i*.19f)
            rows[i].set(w*.12f,top,w*.88f,top+h*.155f)
            p.color=Color.argb(220,255,255,255); c.drawRoundRect(rows[i],18f,18f,p)
            p.color=Color.rgb(28,43,64); p.textAlign=Paint.Align.LEFT
            p.textSize=h*.033f; p.typeface=android.graphics.Typeface.DEFAULT_BOLD
            c.drawText(titles[i],w*.16f,top+h*.045f,p)
            p.textSize=h*.021f; p.typeface=android.graphics.Typeface.DEFAULT
            c.drawText(descriptions[i],w*.16f,top+h*.085f,p)
            p.textSize=h*.024f
            c.drawText("УРОВЕНЬ "+level(i)+"/10",w*.16f,top+h*.13f,p)
            p.color=Color.rgb(255,184,68)
            c.drawRoundRect(RectF(w*.68f,top+h*.035f,w*.84f,top+h*.125f),12f,12f,p)
            p.color=Color.rgb(32,38,53); p.textAlign=Paint.Align.CENTER
            p.textSize=h*.023f
            c.drawText(if(level(i)>=10) "MAX" else "КУПИТЬ",w*.76f,top+h*.09f,p)
            p.color=Color.rgb(50,65,84); p.textSize=h*.018f
            c.drawText(if(level(i)>=10) "МАКСИМУМ" else "ЦЕНА "+cost(i),w*.76f,top+h*.145f,p)
        }
        p.color=Color.rgb(195,211,235); p.textSize=h*.022f
        c.drawText(message,w*.5f,h*.91f,p)
        back.set(w*.40f,h*.93f,w*.60f,h*.99f)
        p.color=Color.rgb(91,150,185); c.drawRoundRect(back,12f,12f,p)
        p.color=Color.WHITE; p.textSize=h*.022f
        c.drawText("НАЗАД",w*.5f,h*.972f,p)
    }
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if(event.action==MotionEvent.ACTION_UP) {
            if(back.contains(event.x,event.y)) { onBack(); return true }
            for(i in 0..2) if(rows[i].contains(event.x,event.y)) {
                val lvl=level(i); val price=cost(i); val balance=prefs.getInt("coins",0)
                if(lvl>=10) message="УЖЕ ДОСТИГНУТ МАКСИМАЛЬНЫЙ УРОВЕНЬ"
                else if(balance<price) message="НЕ ХВАТАЕТ МОНЕТ"
                else {
                    prefs.edit().putInt("coins",balance-price).putInt("upgrade_$i",lvl+1).apply()
                    message="ПОКУПКА УСПЕШНА: УРОВЕНЬ "+(lvl+1)
                }
                invalidate(); return true
            }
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


/**
 * First landscape side-runner gameplay slice.
 * Art is intentionally procedural placeholder geometry until the Blender character
 * and authored environment assets are integrated.
 */
private class SideRunnerView(context: Context, private val mapIndex: Int, private val onExit: () -> Unit) : View(context) {
    private val p = Paint(Paint.ANTI_ALIAS_FLAG)
    private data class Obstacle(var x: Float, val width: Float, val height: Float, val kind: Int)
    private data class Coin(var x: Float, val yOffset: Float, var taken: Boolean = false)
    private data class Powerup(var x: Float, val yOffset: Float, var taken: Boolean = false)
    private val obstacles = mutableListOf<Obstacle>()
    private val coins = mutableListOf<Coin>()
    private val powerups = mutableListOf<Powerup>()
    private var lastFrame = System.nanoTime()
    private var elapsed = 0f
    private var speed = 440f
    private var playerY = 0f
    private var playerVY = 0f
    private var grounded = true
    private var jetpackUntil = 0f
    private var jetpackFuel = 0f
    private var jetpackUsed = false
    private var bootsUntil = 0f
    private var bootsActive = false
    private val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
    private val jumpLevel = prefs.getInt("upgrade_0", 0)
    private val jetLevel = prefs.getInt("upgrade_1", 0)
    private val coinLevel = prefs.getInt("upgrade_2", 0)
    private var runSettled = false
    private var score = 0
    private var runCoins = 0
    private var bankCoins = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE).getInt("coins", 0)
    private var best = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE).getInt("runner_best", 0)
    private var paused = false
    private var dead = false
    private var started = false
    private var nextSpawn = 0f
    private val ground = 0.78f
    private val pauseRect = RectF()
    private val jetRect = RectF()
    private val menuRect = RectF()
    private val actionRect = RectF()

    override fun onDraw(c: Canvas) {
        super.onDraw(c)
        if (width <= 0 || height <= 0) return
        val now = System.nanoTime()
        val dt = ((now - lastFrame) / 1e9f).coerceIn(0f, .033f)
        lastFrame = now
        if (started && !paused && !dead) update(dt)
        drawWorld(c)
        postInvalidateOnAnimation()
    }

    private fun resetRun() {
        elapsed = 0f; speed = width * .62f
        playerY = height * ground; playerVY = 0f; grounded = true
        jetpackUntil = 0f; jetpackFuel = 0f; jetpackUsed = false
        bootsUntil = 0f; bootsActive = false
        score = 0; runCoins = 0; runSettled = false
        obstacles.clear(); coins.clear(); powerups.clear()
        nextSpawn = .8f
        dead = false; paused = false; started = true
    }

    private fun update(dt: Float) {
        elapsed += dt
        speed = (width * (.62f + elapsed * .0035f)).coerceAtMost(width * 1.05f)
        if (elapsed >= nextSpawn) {
            val w = width.toFloat()
            val h = height.toFloat()
            val kind = Random.nextInt(0, 3)
            val ow = w * (.055f + Random.nextFloat() * .035f)
            val oh = h * (.09f + Random.nextFloat() * .12f)
            obstacles.add(Obstacle(w + 20f, ow, oh, kind))
            // A varied, optional coin arc after the obstacle; not every spawn is identical.
            if (Random.nextFloat() < .13f) powerups.add(Powerup(w + ow + w*.20f, .20f))
            if (Random.nextFloat() < .72f) {
                val count = Random.nextInt(2, 6)
                for (i in 0 until count) coins.add(Coin(w + ow + w*.08f + i*w*.045f,
                    h * (.10f + Random.nextFloat() * .025f)))
            }
            nextSpawn = elapsed + Random.nextFloat() * .95f + .85f
        }
        val moving = speed * dt
        obstacles.forEach { it.x -= moving }
        obstacles.removeAll { it.x + it.width < -20f }
        coins.forEach { it.x -= moving }
        coins.removeAll { it.x < -30f || it.taken }
        powerups.forEach { it.x -= moving }
        powerups.removeAll { it.x < -30f || it.taken }

        val px = width * .19f
        val baseY = height * ground
        val flying = elapsed < jetpackUntil
        bootsActive = elapsed < bootsUntil
        if (flying) {
            playerY = height * .38f + kotlin.math.sin(elapsed * 9f) * height * .025f
            playerVY = 0f
        } else {
            playerVY += height * 2.7f * dt
            playerY += playerVY * dt
            if (playerY >= baseY) { playerY = baseY; playerVY = 0f; grounded = true }
        }
        val playerBox = RectF(px-width*.035f, playerY-height*.16f, px+width*.035f, playerY)
        if (!flying && obstacles.any { o ->
            val box = RectF(o.x, baseY-o.height, o.x+o.width, baseY)
            RectF.intersects(playerBox, box)
        }) {
            dead = true
            settleRun()
        }
        coins.forEach { coin ->
            val cy = baseY - height * coin.yOffset
            val dx = coin.x - px
            val dy = cy - (playerY - height*.08f)
            if (dx*dx + dy*dy < (width*.055f)*(width*.055f)) {
                coin.taken = true
                runCoins += 1 + coinLevel
            }
        }
        powerups.forEach { item ->
            val bx=item.x-px
            val by=(baseY-height*item.yOffset)-(playerY-height*.08f)
            if(bx*bx+by*by < (width*.065f)*(width*.065f)) {
                item.taken=true
                bootsUntil=elapsed+5.0f
                bootsActive=true
            }
        }
        score += (dt * 100).toInt()
    }

    private fun settleRun() {
        if (runSettled) return
        runSettled = true
        bankCoins += runCoins
        val prefs = context.getSharedPreferences("grisha_jump", Context.MODE_PRIVATE)
        if (score > best) best = score
        prefs.edit().putInt("coins", bankCoins).putInt("runner_best", best).apply()
    }

    private fun jump() {
        if (!started || dead) { resetRun(); return }
        if (paused) return
        if (grounded) {
            playerVY = -height * (1.22f + jumpLevel*.07f + if(bootsActive) .48f else 0f)
            grounded = false
        }
    }

    private fun activateJetpack() {
        if (!started || dead || paused) return
        if (jetpackUsed) return
        val duration = 2.2f + jetLevel*.45f
        jetpackFuel = duration
        jetpackUntil = elapsed + jetpackFuel
        jetpackFuel = 0f
        jetpackUsed = true
    }

    private fun drawWorld(c: Canvas) {
        val w = width.toFloat(); val h = height.toFloat()
        val colors = when(mapIndex) {
            0 -> intArrayOf(Color.rgb(20,54,91),Color.rgb(30,31,66),Color.rgb(11,19,37))
            1 -> intArrayOf(Color.rgb(76,67,53),Color.rgb(43,45,48),Color.rgb(19,24,29))
            else -> intArrayOf(Color.rgb(31,59,82),Color.rgb(26,39,54),Color.rgb(12,21,34))
        }
        val bg = android.graphics.LinearGradient(0f,0f,w,h,colors,null,android.graphics.Shader.TileMode.CLAMP)
        p.shader = bg; c.drawRect(0f,0f,w,h,p); p.shader = null
        when(mapIndex) {
            0 -> {
                // Street: storefronts, apartment blocks and lit windows.
                for(i in 0..8) {
                    val bw=w*.11f; val x=i*bw; val bh=h*(.18f+(i%4)*.055f)
                    p.color=Color.rgb(27,48,72); c.drawRect(x,h*ground-bh,x+bw*.82f,h*ground,p)
                    p.color=Color.rgb(245,195,103)
                    for(j in 0..2) c.drawRect(x+10f+j*18f,h*ground-bh+15f,x+17f+j*18f,h*ground-bh+25f,p)
                }
                p.color=Color.rgb(40,47,62); c.drawRect(0f,h*ground,w,h,p)
                p.color=Color.rgb(255,185,75); c.drawRect(0f,h*ground,w,h*ground+5f,p)
                p.color=Color.rgb(100,111,126)
                for(i in 0..12) { val x=((i*w/12f-(elapsed*speed*.45f)%(w/12f))); c.drawRoundRect(RectF(x,h*.91f,x+w*.035f,h*.925f),5f,5f,p) }
            }
            1 -> {
                // Factory: industrial halls, chimneys, steam and warning stripes.
                p.color=Color.rgb(59,64,67)
                for(i in 0..5) {
                    val x=i*w*.19f
                    c.drawRect(x,h*.38f,x+w*.16f,h*ground,p)
                    p.color=Color.rgb(94,103,105)
                    c.drawRect(x+w*.025f,h*.29f,x+w*.055f,h*ground,p)
                    c.drawRect(x+w*.105f,h*.20f,x+w*.135f,h*ground,p)
                    p.color=Color.rgb(59,64,67)
                }
                p.color=Color.argb(85,180,190,190)
                for(i in 0..4) c.drawCircle((i*w*.22f+elapsed*18f)%(w+w*.1f),h*(.12f+(i%2)*.07f),h*.055f,p)
                p.color=Color.rgb(39,43,46); c.drawRect(0f,h*ground,w,h,p)
                p.color=Color.rgb(220,153,54); c.drawRect(0f,h*ground,w,h*ground+6f,p)
                for(i in 0..14) {
                    val x=(i*w/14f-(elapsed*speed*.35f)%(w/14f))
                    p.color=if(i%2==0) Color.rgb(245,180,57) else Color.rgb(36,39,42)
                    c.drawRect(x,h*.91f,x+w*.025f,h*.935f,p)
                }
            }
            else -> {
                // Railway: distant freight cars, sleepers and twin steel rails.
                p.color=Color.rgb(47,65,78)
                for(i in 0..4) {
                    val x=i*w*.23f-(elapsed*speed*.10f)%(w*.23f)
                    c.drawRoundRect(RectF(x,h*.39f,x+w*.20f,h*.67f),9f,9f,p)
                    p.color=Color.rgb(135,91,58)
                    c.drawRect(x+w*.015f,h*.43f,x+w*.185f,h*.46f,p)
                    p.color=Color.rgb(47,65,78)
                }
                p.color=Color.rgb(43,47,51); c.drawRect(0f,h*ground,w,h,p)
                for(i in 0..20) {
                    val x=(i*w/20f-(elapsed*speed*.55f)%(w/20f))
                    p.color=Color.rgb(117,81,53)
                    c.drawRoundRect(RectF(x,h*.83f,x+w*.045f,h*.96f),3f,3f,p)
                }
                p.color=Color.rgb(163,176,183)
                c.drawRect(0f,h*.855f,w,h*.875f,p)
                c.drawRect(0f,h*.935f,w,h*.955f,p)
            }
        }
        obstacles.forEach { o ->
            val y=h*ground-o.height
            p.color = when(o.kind) { 0 -> Color.rgb(212,119,55); 1 -> Color.rgb(93,117,137); else -> Color.rgb(183,66,73) }
            c.drawRoundRect(RectF(o.x,y,o.x+o.width,h*ground),9f,9f,p)
            p.color = Color.argb(95,255,255,255)
            c.drawRect(o.x+o.width*.12f,y+8f,o.x+o.width*.25f,h*ground-8f,p)
        }
        coins.forEach { coin ->
            if (!coin.taken) {
                val cy=h*ground-h*coin.yOffset
                p.color=Color.rgb(255,199,48); c.drawCircle(coin.x,cy, h*.022f,p)
                p.color=Color.rgb(255,241,165); c.drawCircle(coin.x,cy,h*.013f,p)
            }
        }
        val px=w*.19f; val py=playerY.takeIf { started } ?: h*ground
        val flying=elapsed<jetpackUntil && started && !dead
        // Character placeholder silhouette; final model will be a Blender-authored 3D rig.
        p.color=Color.argb(70,0,0,0); c.drawOval(px-w*.045f,h*ground-8f,px+w*.045f,h*ground+8f,p)
        p.color=Color.rgb(40,57,84); c.drawRoundRect(RectF(px-w*.025f,py-h*.11f,px+w*.025f,py),10f,10f,p)
        p.color=Color.rgb(246,192,142); c.drawCircle(px,py-h*.145f,h*.045f,p)
        p.color=Color.rgb(26,31,43); c.drawArc(RectF(px-h*.048f,py-h*.195f,px+h*.048f,py-h*.105f),180f,180f,true,p)
        p.color=Color.WHITE; p.textAlign=Paint.Align.CENTER; p.textSize=h*.016f
        c.drawText("ПТТ",px,py-h*.16f,p)
        if (flying) {
            p.color=Color.rgb(255,143,45)
            val flame=android.graphics.Path().apply { moveTo(px-w*.025f,py-h*.08f); lineTo(px-w*.05f,py+h*.04f); lineTo(px,py+h*.01f); lineTo(px+w*.05f,py+h*.04f); lineTo(px+w*.025f,py-h*.08f); close() }
            c.drawPath(flame,p)
        }
        // HUD
        p.color=Color.WHITE; p.textAlign=Paint.Align.LEFT; p.textSize=h*.035f
        c.drawText(arrayOf("УЛИЦА","ЗАВОД","Ж/Д")[mapIndex],w*.035f,h*.17f,p)
        c.drawText("СЧЁТ  $score",w*.035f,h*.07f,p)
        c.drawText("МОНЕТЫ  $bankCoins (+$runCoins)",w*.035f,h*.12f,p)
        p.textAlign=Paint.Align.RIGHT
        c.drawText("РЕКОРД  $best",w*.86f,h*.07f,p)
        pauseRect.set(w*.91f,h*.035f,w*.975f,h*.14f)
        p.color=Color.argb(210,255,255,255); c.drawRoundRect(pauseRect,14f,14f,p)
        p.color=Color.rgb(20,30,48); p.textAlign=Paint.Align.CENTER; p.textSize=h*.045f
        c.drawText("Ⅱ",pauseRect.centerX(),pauseRect.centerY()+h*.015f,p)
        jetRect.set(w*.82f,h*.79f,w*.96f,h*.96f)
        p.color=Color.argb(210,27,42,66); c.drawRoundRect(jetRect,22f,22f,p)
        p.color=Color.WHITE; p.textSize=h*.022f
        c.drawText("РАКЕТА",jetRect.centerX(),jetRect.centerY()+h*.008f,p)
        if (!started || paused || dead) {
            p.color=Color.argb(205,5,12,25); c.drawRect(0f,0f,w,h,p)
            p.color=Color.WHITE; p.textAlign=Paint.Align.CENTER; p.textSize=h*.075f
            val title=when { dead -> "ЗАБЕГ ОКОНЧЕН"; paused -> "ПАУЗА"; else -> "GRISHAJUMP" }
            c.drawText(title,w*.5f,h*.40f,p)
            p.textSize=h*.035f
            val sub=when { dead -> "Счёт: $score   Монеты: $runCoins"; paused -> "Коснись, чтобы продолжить"; else -> "Коснись экрана, чтобы начать" }
            c.drawText(sub,w*.5f,h*.49f,p)
            actionRect.set(w*.36f,h*.53f,w*.64f,h*.65f)
            menuRect.set(w*.36f,h*.72f,w*.64f,h*.84f)
            p.color=Color.rgb(255,183,64)
            c.drawRoundRect(actionRect,16f,16f,p)
            p.color=Color.rgb(25,34,52)
            c.drawText(if(dead) "ЕЩЁ РАЗ" else "ПРОДОЛЖИТЬ",w*.5f,h*.605f,p)
            if (dead) {
                p.color=Color.WHITE
                c.drawText("РЕКОРД: $best",w*.5f,h*.69f,p)
            }
            p.color=Color.rgb(205,216,235)
            c.drawRoundRect(menuRect,16f,16f,p)
            p.color=Color.rgb(25,34,52)
            c.drawText("В МЕНЮ",w*.5f,h*.795f,p)
        }
    }

    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.action == MotionEvent.ACTION_DOWN) {
            val x=event.x; val y=event.y
            if (pauseRect.contains(x,y) && started && !dead) { paused=!paused; return true }
            if (jetRect.contains(x,y) && started && !paused && !dead) { activateJetpack(); return true }
            if (!started || paused || dead) {
                if (started && (paused || dead) && menuRect.contains(x,y)) {
                    settleRun()
                    onExit()
                    return true
                }
                if (paused && actionRect.contains(x,y)) { paused=false; return true }
                if (dead && actionRect.contains(x,y)) { resetRun(); return true }
                if (!started) { resetRun(); return true }
                return true
            }
            jump(); return true
        }
        return true
    }
}
