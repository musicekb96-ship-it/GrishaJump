package ru.hub.grishajump

import android.app.Activity
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.media.MediaPlayer
import android.os.Bundle
import android.view.MotionEvent
import android.view.View
import kotlin.math.abs
import kotlin.math.sin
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

private data class TrackObject(var lane:Int,var z:Float,val kind:Int,var taken:Boolean=false)
private class GrishaRunner(context:Context):View(context){
 private val p=Paint(3); private val prefs=context.getSharedPreferences("grisha_jump",0)
 private var best=prefs.getInt("best_score",0); private var score=0; private var coins=0
 private var started=false; private var dead=false; private var lane=1; private var jump=0f; private var jumpV=0f; private var slide=0f
 private var magnet=0f; private var jet=0f; private var world=0f; private var speed=.34f; private var last=System.nanoTime()
 private var w=400f; private var h=800f; private var scale=1f; private var downX=0f; private var downY=0f
 private val objects= mutableListOf<TrackObject>(); private val ground get()=h*.91f
 override fun onDraw(c:Canvas){super.onDraw(c);if(width<=0||height<=0)return;scale=width/400f;w=400f;h=height/scale
 val now=System.nanoTime();val dt=((now-last)/1e9f).coerceIn(0f,.033f);last=now;if(started&&!dead)update(dt)
 c.save();c.scale(scale,scale);drawScene(c);c.restore();postInvalidateOnAnimation()}
 private fun startGame(){started=true;dead=false;lane=1;jump=0f;jumpV=0f;slide=0f;magnet=0f;jet=0f;world=0f;speed=.34f;score=0;coins=0;objects.clear();for(i in 0..15)spawn(.05f+i*.065f)}
 private fun spawn(z:Float=1.1f){val l=Random.nextInt(3);objects.add(TrackObject(l,z,Random.nextInt(7)));if(Random.nextFloat()<.9f)objects.add(TrackObject(l,z+.035f,5))}
 private fun update(dt:Float){world+=dt;speed=min(.62f,.34f+score*.00001f);if(magnet>0)magnet-=dt;if(jet>0)jet-=dt
 if(jumpV!=0f){jumpV-=2.2f*dt;jump+=jumpV*dt;if(jump<=0){jump=0f;jumpV=0f}};if(slide>0)slide-=dt
 objects.forEach{it.z-=speed*dt};objects.removeAll{it.z<-.06f||it.taken};if(objects.none{it.z>.88f})spawn(1.12f)
 score+=(speed*dt*100).toInt()
 for(o in objects)if(o.z<.12f&&o.z>-.015f&&o.lane==lane){if(o.kind==5){o.taken=true;coins++;score+=25}
 else if(o.kind==4){o.taken=true;jet=5.5f}
 else if(o.kind==6){o.taken=true;magnet=7f}
 else if(jet<=0f){val safe=when(o.kind){0->jump>.12f;1->slide>0;2->jump>.15f;3->jump>.1f;else->false};if(!safe){dead=true;if(score>best){best=score;prefs.edit().putInt("best_score",best).apply()}}}}
 }
 override fun onTouchEvent(e:MotionEvent):Boolean{if(e.action==0){downX=e.x/scale;downY=e.y/scale;return true};if(e.action==1){val dx=e.x/scale-downX;val dy=e.y/scale-downY
 if(!started||dead){startGame();return true};if(abs(dx)>32)lane=(lane+if(dx>0)1 else -1).coerceIn(0,2) else if(abs(dy)>32){if(dy<0&&jump==0f)jumpV=1.55f else if(dy>0&&jump==0f)slide=.7f}else if(jump==0f)jumpV=1.55f;invalidate();return true};return true}
 private fun xLane(l:Int,z:Float)=200f+(l-1)*(18f+z.coerceIn(0f,1f)*72f)
 private fun drawScene(c:Canvas){p.shader=android.graphics.LinearGradient(0f,0f,0f,h,Color.rgb(69,142,177),Color.rgb(23,30,43),Shader.TileMode.CLAMP);c.drawRect(0f,0f,w,h,p);p.shader=null
 for(i in 0..6){val x=i*76f-(world*18%76);p.color=Color.rgb(54,73,81);c.drawRect(x,h*.29f,x+44,h*.53f,p)}
 val hz=h*.34f;val road=android.graphics.Path().apply{moveTo(157f,hz);lineTo(243f,hz);lineTo(400f,ground);lineTo(0f,ground);close()};p.color=Color.rgb(76,78,79);c.drawPath(road,p)
 for(i in 0..18){val z=i/18f;val y=hz+(ground-hz)*z*z;val half=8+z*206;p.color=Color.rgb(108,73,52);c.drawRect(200-half,y,200+half,y+2+z*8,p)}
 for(k in 0..3){p.color=Color.LTGRAY;p.strokeWidth=2f;c.drawLine(200+(k-1.5f)*22,hz,200+(k-1.5f)*136,ground,p)}
 for(i in 0..2)drawCrane(c,i*175f-(world*25%175),h*.43f)
 objects.sortedBy{it.z}.forEach{drawObject(c,it)}
 drawRunner(c);drawHud(c)
 if(!started){p.color=Color.argb(210,4,14,30);c.drawRect(0f,0f,w,h,p);p.textAlign=Paint.Align.CENTER;p.color=Color.rgb(255,204,49);p.textSize=33f;p.typeface=Typeface.create("sans-serif-black",1);c.drawText("GRISHA SUBWAY",200f,h*.3f,p);p.color=Color.WHITE;p.textSize=17f;c.drawText("ЖЕЛЕЗНОДОРОЖНЫЙ ЗАБЕГ",200f,h*.36f,p);p.color=Color.rgb(202,48,42);c.drawRoundRect(RectF(65f,h*.47f,335f,h*.56f),20f,20f,p);p.color=Color.WHITE;p.textSize=22f;c.drawText("ИГРАТЬ",200f,h*.53f,p);p.textSize=13f;c.drawText("Свайп в стороны, вверх: прыжок, вниз: подкат",200f,h*.63f,p);p.textAlign=Paint.Align.LEFT}
 if(dead){p.color=Color.argb(210,0,0,0);c.drawRect(0f,0f,w,h,p);p.color=Color.WHITE;p.textAlign=Paint.Align.CENTER;p.textSize=29f;c.drawText("ПОЙМАЛИ!",200f,h*.45f,p);p.textSize=18f;c.drawText("Счёт "+score+"   Рекорд "+best,200f,h*.51f,p);c.drawText("Коснись, чтобы повторить",200f,h*.57f,p);p.textAlign=Paint.Align.LEFT}}
 private fun drawCrane(c:Canvas,x:Float,y:Float){c.save();c.translate(x,y);p.color=Color.rgb(218,151,35);c.drawRoundRect(RectF(0f,0f,95f,37f),7f,7f,p);p.color=Color.DKGRAY;c.drawRect(55f,-13f,86f,7f,p);p.color=Color.BLACK;c.drawCircle(20f,39f,10f,p);c.drawCircle(75f,39f,10f,p);p.color=Color.rgb(240,185,66);p.strokeWidth=5f;c.drawLine(18f,0f,56f,-90f,p);c.drawLine(56f,-90f,145f,-90f,p);c.drawLine(56f,-90f,56f,-12f,p);c.restore()}
 private fun drawObject(oCanvas:Canvas,o:TrackObject){val z=o.z.coerceIn(.02f,1.15f);val x=xLane(o.lane,z);val y=h*.34f+(ground-h*.34f)*z*z;val s=.18f+z*1.35f;oCanvas.save();oCanvas.translate(x,y);oCanvas.scale(s,s)
 when(o.kind){0->{p.color=Color.rgb(130,85,53);oCanvas.drawRoundRect(RectF(-42f,-12f,42f,8f),5f,5f,p);p.color=Color.rgb(195,148,91);for(i in -3..3)oCanvas.drawRect(i*11f-2,-14f,i*11f+2,10f,p)}
 1->{p.color=Color.DKGRAY;oCanvas.drawRoundRect(RectF(-37f,-42f,37f,9f),8f,8f,p);p.color=Color.YELLOW;oCanvas.drawRect(-38f,-45f,38f,-34f,p)}
 2->{p.color=Color.rgb(119,132,142);oCanvas.drawRect(-35f,-52f,35f,8f,p);p.color=Color.RED;oCanvas.drawRect(-39f,-52f,39f,-44f,p)}
 3->{p.color=Color.rgb(170,115,46);oCanvas.drawRect(-35f,-23f,35f,8f,p);p.color=Color.rgb(235,185,90);for(i in -2..2)oCanvas.drawRect(i*13f-3,-26f,i*13f+3,8f,p)}
 4->{p.color=Color.rgb(35,55,72);oCanvas.drawRoundRect(RectF(-17f,-38f,17f,5f),7f,7f,p);p.color=Color.rgb(255,135,35);oCanvas.drawRect(-10f,4f,-4f,22f,p);oCanvas.drawRect(4f,4f,10f,22f,p)}
 5->{p.color=Color.rgb(255,205,45);oCanvas.drawCircle(0f,-24f,10f,p);p.color=Color.WHITE;oCanvas.drawCircle(-3f,-28f,3f,p)}
 6->{p.color=Color.CYAN;oCanvas.drawCircle(0f,-24f,13f,p);p.color=Color.WHITE;oCanvas.drawCircle(0f,-24f,5f,p)}};oCanvas.restore()}
 private fun drawRunner(c:Canvas){val x=xLane(lane,1f);val y=ground-6f-(if(jet>0)110f else jump*115f);val crouch=if(slide>0)18f else 0f;val stride=sin(world*17)*12
 p.color=Color.argb(70,0,0,0);c.drawOval(RectF(x-31,ground-5,x+31,ground+7),p);p.strokeWidth=13f;p.strokeCap=Paint.Cap.ROUND;p.color=Color.rgb(37,44,55);c.drawLine(x-10,y-35+crouch,x-17+stride,y-13+crouch,p);c.drawLine(x+10,y-35+crouch,x+17-stride,y-13+crouch,p)
 p.color=Color.rgb(145,32,39);c.drawRoundRect(RectF(x-24,y-94+crouch,x+24,y-31+crouch),13f,13f,p);p.color=Color.rgb(57,48,43);c.drawOval(RectF(x-17,y-132+crouch,x+17,y-91+crouch),p);p.color=Color.rgb(43,54,67);c.drawRoundRect(RectF(x+12,y-89+crouch,x+29,y-51+crouch),6f,6f,p)
 if(jet>0){p.color=Color.rgb(255,126,28);c.drawOval(RectF(x-18,y+3,x-5,y+42),p);c.drawOval(RectF(x+5,y+3,x+18,y+42),p)}}
 private fun drawHud(c:Canvas){p.color=Color.argb(160,5,17,31);c.drawRoundRect(RectF(12f,14f,174f,66f),14f,14f,p);p.color=Color.WHITE;p.textSize=18f;c.drawText("★ "+score,25f,38f,p);p.textSize=13f;c.drawText("● "+coins+"   РЕКОРД "+best,25f,57f,p);if(magnet>0||jet>0){p.color=Color.YELLOW;p.textSize=14f;c.drawText(if(magnet>0)"МАГНИТ" else "РЮКЗАК",260f,37f,p)}}
}