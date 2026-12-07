const { onSchedule } = require('firebase-functions/v2/scheduler');
const { logger } = require('firebase-functions');
const { initializeApp } = require('firebase-admin/app');
const {
  getFirestore,
  FieldValue,
  Timestamp,
} = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();
const db = getFirestore();
const messaging = getMessaging();

const TIMEZONE = 'Asia/Jakarta';

/**
 * Mengembalikan Timestamp batas 00:00 UTC untuk tanggal kalender hari ini di WIB.
 * Karena tanggal_kembali disimpan pada pukul 12:00 UTC, dokumen dengan
 * tanggal_kembali < batas ini berarti sudah melewati tanggal pengembalian.
 */
function todayUtcMidnightBoundary() {
  const nowJakarta = new Date(Date.now() + 7 * 60 * 60 * 1000);
  return Timestamp.fromMillis(
    Date.UTC(
      nowJakarta.getUTCFullYear(),
      nowJakarta.getUTCMonth(),
      nowJakarta.getUTCDate(),
      0,
      0,
      0,
    ),
  );
}

/**
 * Membatalkan otomatis pengajuan `approved` yang melewati tanggal kembali
 * tanpa serah terima, lalu membebaskan `active_schedules` pada item terkait.
 */
exports.autoCancelExpiredApproved = onSchedule(
  { schedule: '0 1 * * *', timeZone: TIMEZONE },
  async () => {
    const cutoff = todayUtcMidnightBoundary();
    const snap = await db
      .collection('borrowings')
      .where('status', '==', 'approved')
      .where('tanggal_kembali', '<', cutoff)
      .get();

    if (snap.empty) {
      logger.info('Tidak ada jadwal approved yang kedaluwarsa.');
      return;
    }

    let cancelled = 0;
    for (const doc of snap.docs) {
      const data = doc.data();
      const borrowRef = doc.ref;
      const itemRef = db.collection('items').doc(data.item_id);

      await db.runTransaction(async (tx) => {
        const freshBorrow = await tx.get(borrowRef);
        if (!freshBorrow.exists || freshBorrow.data().status !== 'approved') {
          return;
        }
        const itemSnap = await tx.get(itemRef);
        if (itemSnap.exists) {
          tx.update(itemRef, {
            [`active_schedules.${doc.id}`]: FieldValue.delete(),
            updated_at: FieldValue.serverTimestamp(),
          });
        }
        const reason =
          'Dibatalkan otomatis oleh sistem karena melewati tanggal kembali tanpa serah terima.';
        tx.update(borrowRef, {
          status: 'cancelled',
          catatan_pengembalian: reason,
          catatan_admin: reason,
        });
        cancelled++;
      });
    }

    logger.info(`autoCancelExpiredApproved membatalkan ${cancelled} transaksi.`);
  },
);

/**
 * Mengirim notifikasi FCM harian pukul 08:00 WIB untuk peminjaman `borrowed`
 * yang sudah melewati tanggal kembali (peminjam & ringkasan ke admin).
 */
exports.sendOverdueReminders = onSchedule(
  { schedule: '0 8 * * *', timeZone: TIMEZONE },
  async () => {
    const cutoff = todayUtcMidnightBoundary();
    const overdueSnap = await db
      .collection('borrowings')
      .where('status', '==', 'borrowed')
      .where('tanggal_kembali', '<', cutoff)
      .get();

    if (overdueSnap.empty) {
      logger.info('Tidak ada peminjaman yang terlambat hari ini.');
      return;
    }

    const userIds = [
      ...new Set(overdueSnap.docs.map((d) => d.data().user_id).filter(Boolean)),
    ];
    const tokenCache = new Map();

    await Promise.all(
      userIds.map(async (uid) => {
        const userDoc = await db.collection('users').doc(uid).get();
        const tokens = userDoc.exists ? userDoc.data().fcm_tokens : [];
        if (Array.isArray(tokens) && tokens.length > 0) {
          tokenCache.set(uid, tokens);
        }
      }),
    );

    let sentCount = 0;
    for (const doc of overdueSnap.docs) {
      const data = doc.data();
      const tokens = tokenCache.get(data.user_id) || [];
      if (tokens.length === 0) continue;

      const response = await messaging.sendEachForMulticast({
        tokens,
        notification: {
          title: 'Pengingat Pengembalian SiMikro',
          body: `${data.nama_alat} (${data.jumlah} unit) melewati batas pengembalian. Segera kembalikan ke sekretariat HMP Mikroptik.`,
        },
        data: {
          borrow_id: doc.id,
          type: 'overdue_reminder',
        },
      });
      sentCount += response.successCount;

      const invalidTokens = [];
      response.responses.forEach((res, idx) => {
        if (
          !res.success &&
          res.error &&
          (res.error.code === 'messaging/registration-token-not-registered' ||
            res.error.code === 'messaging/invalid-registration-token')
        ) {
          invalidTokens.push(tokens[idx]);
        }
      });

      if (invalidTokens.length > 0) {
        await db
          .collection('users')
          .doc(data.user_id)
          .update({
            fcm_tokens: FieldValue.arrayRemove(...invalidTokens),
          });
      }
    }

    const adminsSnap = await db
      .collection('users')
      .where('role', '==', 'admin')
      .get();
    const adminTokens = [];
    adminsSnap.forEach((doc) => {
      const tokens = doc.data().fcm_tokens;
      if (Array.isArray(tokens)) adminTokens.push(...tokens);
    });

    if (adminTokens.length > 0) {
      await messaging.sendEachForMulticast({
        tokens: [...new Set(adminTokens)],
        notification: {
          title: 'Ringkasan Keterlambatan SiMikro',
          body: `Terdapat ${overdueSnap.size} peminjaman yang melewati tanggal kembali.`,
        },
        data: { type: 'admin_overdue_summary' },
      });
    }

    logger.info(
      `sendOverdueReminders selesai: ${overdueSnap.size} terlambat, ${sentCount} pesan peminjam terkirim.`,
    );
  },
);
