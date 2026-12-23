package lu.ios.biokinetics.calculator

import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.text.TextPaint
import android.text.TextUtils
import java.io.ByteArrayOutputStream
import kotlin.math.max
import lu.ios.biokinetics.shared.PrintedReport
import lu.ios.biokinetics.ui.orNull

private const val WIDTH = 595
private const val HEIGHT = 842
private const val MARGIN = 44f
private const val TIME_COLUMN = 72f

private const val INK = Color.BLACK
private const val MUTED = 0x993C3C43.toInt()

/** The results on one sheet of A4, as a PDF. */
fun printed(report: PrintedReport): ByteArray {
    val document = PdfDocument()
    val page = document.startPage(PdfDocument.PageInfo.Builder(WIDTH, HEIGHT, 1).create())
    page.canvas.draw(report)
    document.finishPage(page)
    return ByteArrayOutputStream().also(document::writeTo).also { document.close() }.toByteArray()
}

private fun paint(size: Float, color: Int = INK, typeface: Typeface = Typeface.DEFAULT) = TextPaint(Paint.ANTI_ALIAS_FLAG).also {
    it.textSize = size
    it.color = color
    it.typeface = typeface
}

private fun fill(color: Int) = Paint().also { it.color = color }

private fun Canvas.draw(report: PrintedReport) {
    val pageWidth = WIDTH - MARGIN * 2
    var y = 42f

    /** A line of its own; the next goes under it. */
    fun line(text: String, paint: TextPaint) {
        drawText(text, MARGIN, y - paint.ascent(), paint)
        y += paint.descent() - paint.ascent() + 2
    }
    line(report.title, paint(18f, typeface = Typeface.DEFAULT_BOLD))
    y += 4
    line(report.subtitle, paint(10f, MUTED))
    report.note.orNull()?.let {
        y += 2
        line(it, paint(10f, 0xFFFF9500.toInt(), Typeface.DEFAULT_BOLD))
    }
    y += 14

    val headers = report.headers
    val column = max(60f, (pageWidth - TIME_COLUMN) / max(1, headers.size - 1))

    /** The time to the left of its column, the rest to the right of theirs. */
    fun cells(texts: Array<String>, height: Float, first: TextPaint, rest: TextPaint) = texts.forEachIndexed { index, text ->
        val paint = if (index == 0) first else rest
        val width = if (index == 0) TIME_COLUMN else column
        val left = if (index == 0) MARGIN else MARGIN + TIME_COLUMN + (index - 1) * column
        val shown = TextUtils.ellipsize(text, paint, width - 2, TextUtils.TruncateAt.END).toString()
        val x = if (index == 0) left else left + width - paint.measureText(shown)
        drawText(shown, x, y + (height - paint.ascent() - paint.descent()) / 2, paint)
    }

    drawRect(MARGIN, y, MARGIN + pageWidth, y + 18, fill(0xFFE5E5EA.toInt()))
    val bold = paint(8f, typeface = Typeface.DEFAULT_BOLD)
    cells(headers.map { if (it.length > 14) it.take(12) + "…" else it }.toTypedArray(), 18f, bold, bold)
    y += 20

    val time = paint(7.5f, typeface = Typeface.MONOSPACE)
    val value = paint(7.5f, MUTED, Typeface.MONOSPACE)
    val stripe = fill(0xFFF2F2F7.toInt())
    val rows = report.rowCount
    val shown = minOf(rows, ((HEIGHT - y - MARGIN) / 12).toLong())
    for (row in 0 until shown) {
        if (row % 2 == 1L) drawRect(MARGIN, y, MARGIN + pageWidth, y + 11, stripe)
        cells(report.row(row), 11f, time, value)
        y += 12
    }
    if (rows > shown) {
        y += 6
        line(report.moreRows(rows - shown), paint(8f, MUTED, Typeface.defaultFromStyle(Typeface.ITALIC)))
    }

    drawLine(MARGIN, HEIGHT - 30f, WIDTH - MARGIN, HEIGHT - 30f, Paint().also { it.color = 0x4A3C3C43; it.strokeWidth = 0.5f })
    val footer = paint(8f, MUTED)
    drawText(report.footer, MARGIN, HEIGHT - 24 - footer.ascent(), footer)
}
