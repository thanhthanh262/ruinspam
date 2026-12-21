"""Cloud Function nhận báo cáo spam (Firebase Functions, Python gen 2).

Client gửi kèm ID token Google và tự xác minh ở đây, nên app không cần
Firebase SDK. Mọi ghi vào Firestore đều đi qua function này: client không
được ghi thẳng, xem firestore.rules.

Function chỉ nhận và cất báo cáo. Việc chấm điểm nằm ở tool/community.py
chạy theo lịch, để một báo cáo ác ý không đổi được trạng thái một số ngay.
"""

import time

import firebase_admin
from firebase_admin import firestore
from firebase_functions import https_fn
from firebase_functions.params import StringParam
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token

import scoring

firebase_admin.initialize_app()

# Tham số, không phải biến môi trường thường: thiếu giá trị thì deploy dừng
# ngay, thay vì function chạy được nhưng từ chối mọi token với lỗi 401 khó hiểu.
GOOGLE_CLIENT_ID = StringParam("GOOGLE_CLIENT_ID")

MOT_NGAY_MS = scoring.MOT_NGAY_MS


def _loi(ma, thong_bao):
    return https_fn.Response(
        f'{{"loi":"{thong_bao}"}}', status=ma, mimetype="application/json"
    )


def _uid(req):
    """uid Google của người gửi, hoặc None nếu token sai."""
    header = req.headers.get("Authorization", "")
    if not header.startswith("Bearer "):
        return None
    try:
        claims = id_token.verify_oauth2_token(
            header[7:], google_requests.Request(), GOOGLE_CLIENT_ID.value()
        )
    except ValueError:
        return None
    if claims.get("iss") not in ("accounts.google.com",
                                 "https://accounts.google.com"):
        return None
    return claims.get("sub")


@https_fn.on_request(region="asia-southeast1")
def report(req: https_fn.Request) -> https_fn.Response:
    """Nhận một báo cáo. Một tài khoản chỉ có một báo cáo cho mỗi số."""
    if req.method != "POST":
        return _loi(405, "chi nhan POST")
    uid = _uid(req)
    if uid is None:
        return _loi(401, "token khong hop le")

    body = req.get_json(silent=True) or {}
    so = scoring.chuan_hoa(str(body.get("so", "")))
    nguon = body.get("nguon")
    nhan = body.get("nhan", scoring.NHAN_MAC_DINH)
    phan_bien = bool(body.get("phan_bien", False))
    if len(so) < 3 or nguon not in scoring.TRONG_SO_NGUON:
        return _loi(400, "so hoac nguon khong hop le")
    if nhan not in scoring.NHAN_HOP_LE:
        return _loi(400, "nhan khong hop le")

    db = firestore.client()
    now = int(time.time() * 1000)
    if scoring.qua_han_muc(_dem_trong_ngay(db, uid, now)):
        return _loi(429, "da vuot han muc moi ngay")

    tk = _tai_khoan(db, uid, now)
    db.collection("reports").document(f"{uid}_{so}").set({
        "so": so,
        "tai_khoan": uid,
        "nguon": nguon,
        "nhan": nhan,
        "phan_bien": phan_bien,
        "ngay": now,
        "tai_khoan_tao": tk["tao"],
        "tin_cay": tk["tin_cay"],
    })
    return https_fn.Response('{"ok":true}', mimetype="application/json")


@https_fn.on_request(region="asia-southeast1")
def delete_account(req: https_fn.Request) -> https_fn.Response:
    """Google Play bắt buộc với app có đăng nhập: xoá tài khoản phải xoá
    luôn báo cáo của người đó. Điểm các số liên quan được tính lại ở lần
    chạy theo lịch kế tiếp."""
    if req.method != "POST":
        return _loi(405, "chi nhan POST")
    uid = _uid(req)
    if uid is None:
        return _loi(401, "token khong hop le")
    db = firestore.client()
    xoa = 0
    for d in db.collection("reports").where("tai_khoan", "==", uid).stream():
        d.reference.delete()
        xoa += 1
    db.collection("accounts").document(uid).delete()
    return https_fn.Response(
        f'{{"ok":true,"da_xoa":{xoa}}}', mimetype="application/json"
    )


def _dem_trong_ngay(db, uid, now):
    moc = now - MOT_NGAY_MS
    q = (db.collection("reports")
         .where("tai_khoan", "==", uid)
         .where("ngay", ">=", moc))
    return sum(1 for _ in q.stream())


def _tai_khoan(db, uid, now):
    """Ngày tạo và độ tin cậy. Lần đầu gặp thì tạo mới."""
    ref = db.collection("accounts").document(uid)
    snap = ref.get()
    if snap.exists:
        d = snap.to_dict()
        return {"tao": d.get("tao", now), "tin_cay": d.get("tin_cay", 1.0)}
    ref.set({"tao": now, "tin_cay": 1.0})
    return {"tao": now, "tin_cay": 1.0}
