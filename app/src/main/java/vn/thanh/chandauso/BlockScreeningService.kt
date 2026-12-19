package vn.thanh.chandauso

import android.telecom.Call
import android.telecom.CallScreeningService

/** Hệ thống gọi service này cho mỗi cuộc gọi đến khi app là ứng dụng chặn cuộc gọi mặc định. */
class BlockScreeningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        val isIncoming = details.callDirection == Call.Details.DIRECTION_INCOMING
        val number = details.handle?.schemeSpecificPart
        val store = PrefixStore(this)
        val hit = if (isIncoming) store.match(number) else null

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
