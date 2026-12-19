package vn.thanh.chandauso

import android.telecom.Call
import android.telecom.CallScreeningService

/**
 * Hệ thống chỉ gọi service này cho CUỘC GỌI ĐẾN khi app giữ vai trò chặn cuộc gọi mặc định.
 * Không kiểm tra details.callDirection: một số máy (Samsung, Xiaomi...) báo DIRECTION_UNKNOWN
 * thay vì DIRECTION_INCOMING, khiến việc kiểm tra đó bỏ sót cuộc gọi cần chặn.
 */
class BlockScreeningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        val number = details.handle?.schemeSpecificPart
        val store = PrefixStore(this)
        val hit = store.match(number)

        // Ghi lại MỌI cuộc gọi service nhận được, để chẩn đoán khi app không chặn như mong đợi.
        store.addSeen(number, hit)

        val response = if (hit != null) {
            store.addLog(number ?: "?", hit)
            CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSkipCallLog(false)
                .setSkipNotification(true)
                .build()
        } else {
            CallResponse.Builder().build()
        }
        respondToCall(details, response)
    }
}
