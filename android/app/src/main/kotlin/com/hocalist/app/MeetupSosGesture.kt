package com.hocalist.app

import android.view.MotionEvent

internal class MeetupSosGesture(
    density: Float,
    private val alert: (String) -> Unit,
) {
    data class Window(val meeting: String, val starts: Long, val ends: Long)

    var windows: List<Window> = emptyList()
    private val slop = 24 * density
    private var anchor = -1
    private var second = -1
    private var firstTime = 0L
    private var secondTime = 0L
    private var anchorX = 0f
    private var anchorY = 0f
    private var secondX = 0f
    private var secondY = 0f
    private var taps = 0
    private var capturing = false
    private var available = false
    private var meeting: String? = null

    fun reset() {
        anchor = -1
        second = -1
        taps = 0
        capturing = false
        available = false
        meeting = null
    }

    fun handle(event: MotionEvent, cancelPreviousTouch: () -> Unit): Boolean {
        val action = event.actionMasked
        val pointer = event.getPointerId(event.actionIndex)
        val elapsed = event.eventTime - firstTime
        if (action == MotionEvent.ACTION_DOWN) {
            reset()
            val now = System.currentTimeMillis()
            meeting = windows.singleOrNull { now >= it.starts && now <= it.ends }?.meeting
            if (meeting != null) {
                anchor = pointer
                anchorX = event.x
                anchorY = event.y
                firstTime = event.eventTime
                available = true
            }
            return false
        }
        if (anchor == -1 && !capturing) return false
        val wasCapturing = capturing
        if (elapsed > 4500) available = false
        val firstIndex = event.findPointerIndex(anchor)
        if (firstIndex < 0 || moved(event, firstIndex, anchorX, anchorY)) available = false
        when (action) {
            MotionEvent.ACTION_POINTER_DOWN -> {
                if (available && elapsed >= 250 && event.pointerCount == 2 && second == -1) {
                    if (!capturing) cancelPreviousTouch()
                    capturing = true
                    second = pointer
                    secondTime = event.eventTime
                    secondX = event.getX(event.actionIndex)
                    secondY = event.getY(event.actionIndex)
                } else {
                    available = false
                }
            }
            MotionEvent.ACTION_MOVE -> {
                val index = event.findPointerIndex(second)
                if (second != -1 && (index < 0 || moved(event, index, secondX, secondY))) available = false
            }
            MotionEvent.ACTION_POINTER_UP -> {
                if (pointer == second) {
                    if (available && event.eventTime - secondTime <= 350 &&
                        !moved(event, event.actionIndex, secondX, secondY)) {
                        taps++
                        if (taps == 5) {
                            available = false
                            val now = System.currentTimeMillis()
                            val match = windows.singleOrNull { now >= it.starts && now <= it.ends }
                            if (match?.meeting == meeting) match?.let { alert(it.meeting) }
                        }
                    } else {
                        available = false
                    }
                    second = -1
                }
                if (pointer == anchor) {
                    anchor = -1
                    available = false
                }
            }
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> reset()
        }
        return wasCapturing || capturing
    }

    private fun moved(event: MotionEvent, index: Int, x: Float, y: Float): Boolean =
        kotlin.math.abs(event.getX(index) - x) > slop || kotlin.math.abs(event.getY(index) - y) > slop
}
