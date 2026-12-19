package vn.thanh.chandauso

import android.app.Activity
import android.app.AlertDialog
import android.app.role.RoleManager
import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.text.InputType
import android.view.Gravity
import android.view.View
import android.widget.*

class MainActivity : Activity() {
    private lateinit var store: PrefixStore
    private lateinit var roleStatus: TextView
    private lateinit var listBox: LinearLayout
    private lateinit var logBox: TextView
    private lateinit var seenBox: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        store = PrefixStore(this)
        val pad = (16 * resources.displayMetrics.density).toInt()

        val root = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL; setPadding(pad, pad, pad, pad) }

        root.addView(TextView(this).apply { text = "Chặn cuộc gọi theo đầu số"; textSize = 22f; setTypeface(null, Typeface.BOLD) })

        roleStatus = TextView(this).apply { setPadding(0, pad / 2, 0, 0) }
        root.addView(roleStatus)
        root.addView(Button(this).apply { text = "Đặt làm ứng dụng chặn cuộc gọi"; setOnClickListener { requestRole() } })

        root.addView(Switch(this).apply {
            text = "Bật chặn"; isChecked = store.enabled
            setOnCheckedChangeListener { _, c -> store.enabled = c }
        })

        val row = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        val input = EditText(this).apply {
            hint = "Đầu số, ví dụ 024, 0868, +1"
            inputType = InputType.TYPE_CLASS_PHONE
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        row.addView(input)
        row.addView(Button(this).apply {
            text = "Thêm"
            setOnClickListener {
                if (store.add(input.text.toString())) { input.setText(""); refresh() }
                else toast("Đầu số không hợp lệ hoặc đã có")
            }
        })
        root.addView(row)

        val testRow = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        val testInput = EditText(this).apply {
            hint = "Thử một số, ví dụ 0708123456"
            inputType = InputType.TYPE_CLASS_PHONE
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        }
        testRow.addView(testInput)
        testRow.addView(Button(this).apply {
            text = "Thử"
            setOnClickListener {
                val raw = testInput.text.toString()
                if (raw.isBlank()) { toast("Nhập một số để thử"); return@setOnClickListener }
                val hit = PrefixMatcher.match(raw, store.prefixes())
                val msg = "Số gốc: $raw\nChuẩn hoá: ${PrefixMatcher.normalize(raw)}\n\n" +
                    if (hit != null) "→ SẼ CHẶN (khớp đầu số $hit)" else "→ KHÔNG chặn (không khớp đầu số nào)"
                AlertDialog.Builder(this@MainActivity).setTitle("Kết quả thử")
                    .setMessage(msg).setPositiveButton("OK", null).show()
            }
        })
        root.addView(header("Thử so khớp (không cần cuộc gọi thật)"))
        root.addView(testRow)

        root.addView(header("Danh sách đầu số đang chặn"))
        listBox = LinearLayout(this).apply { orientation = LinearLayout.VERTICAL }
        root.addView(listBox)

        val logHeader = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        logHeader.addView(header("Cuộc gọi đã chặn").apply {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        logHeader.addView(Button(this).apply { text = "Xoá"; setOnClickListener { store.clearLog(); refresh() } })
        root.addView(logHeader)
        logBox = TextView(this).apply { textSize = 14f }
        root.addView(logBox)

        val seenHeader = LinearLayout(this).apply { orientation = LinearLayout.HORIZONTAL; gravity = Gravity.CENTER_VERTICAL }
        seenHeader.addView(header("Chẩn đoán — mọi cuộc gọi app nhận được").apply {
            layoutParams = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f)
        })
        seenHeader.addView(Button(this).apply { text = "Xoá"; setOnClickListener { store.clearSeen(); refresh() } })
        root.addView(seenHeader)
        root.addView(TextView(this).apply {
            text = "Nếu mục này trống sau khi có cuộc gọi đến thì app chưa được hệ thống gọi tới (vấn đề quyền), chứ không phải sai đầu số."
            textSize = 13f
        })
        seenBox = TextView(this).apply { textSize = 13f; setPadding(0, 8, 0, 0) }
        root.addView(seenBox)

        setContentView(ScrollView(this).apply { addView(root) })
    }

    override fun onResume() { super.onResume(); refresh() }

    private fun header(t: String) = TextView(this).apply {
        text = t; textSize = 17f; setTypeface(null, Typeface.BOLD); setPadding(0, 32, 0, 8)
    }

    private fun refresh() {
        val rm = getSystemService(RoleManager::class.java)
        val held = rm.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
        roleStatus.text = if (held) "✅ Đã là ứng dụng chặn cuộc gọi mặc định"
                          else "⚠️ Chưa được cấp quyền: app chưa chặn được cuộc gọi"

        listBox.removeAllViews()
        val ps = store.prefixes()
        if (ps.isEmpty()) listBox.addView(TextView(this).apply { text = "(chưa có)" })
        ps.forEach { p ->
            listBox.addView(TextView(this).apply {
                text = "•  $p*      (nhấn giữ để xoá)"; textSize = 16f; setPadding(0, 12, 0, 12)
                setOnLongClickListener {
                    AlertDialog.Builder(this@MainActivity).setMessage("Xoá đầu số $p?")
                        .setPositiveButton("Xoá") { _, _ -> store.remove(p); refresh() }
                        .setNegativeButton("Huỷ", null).show(); true
                }
            })
        }
        val log = store.log()
        logBox.text = if (log.isEmpty()) "(chưa có)" else log.joinToString("\n")
        val seen = store.seen()
        seenBox.text = if (seen.isEmpty()) "(chưa có)" else seen.joinToString("\n")
    }

    private fun requestRole() {
        val rm = getSystemService(RoleManager::class.java)
        if (!rm.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) { toast("Máy không hỗ trợ"); return }
        @Suppress("DEPRECATION")
        startActivityForResult(rm.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING), 1)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data); refresh()
    }

    private fun toast(s: String) = Toast.makeText(this, s, Toast.LENGTH_SHORT).show()
}
