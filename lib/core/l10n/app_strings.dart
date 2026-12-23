/// Bilingual EN / ID Localization Dictionary (PRD Multi-language ready)
class AppStrings {
  const AppStrings._(this.lang);

  final String lang; // 'en' | 'id'
  bool get isId => lang == 'id';

  static AppStrings of(String langCode) => AppStrings._(langCode);

  // Navigation
  String get navInsights => isId ? 'Analitik' : 'Insights';
  String get navHome => isId ? 'Beranda' : 'Home';
  String get navCards => isId ? 'Kartu' : 'Cards';

  // Home Dashboard
  String get totalBalance => isId ? 'Total saldo' : 'Total balance';
  String get send => isId ? 'Kirim' : 'Send';
  String get request => isId ? 'Minta' : 'Request';
  String get recordAction => isId ? 'Catat' : 'Record';
  String get transferAction => isId ? 'Transfer' : 'Transfer';
  String get recordExpense => isId ? 'Pengeluaran' : 'Expense';
  String get recordIncome => isId ? 'Pemasukan' : 'Income';
  String get transferOut => isId ? 'Transfer' : 'Transfer';
  String get transferIn => isId ? 'Terima' : 'Receive';
  String get topUpLabel => 'Top Up';
  String get transferHeroTitle =>
      isId ? 'Pindah Saldo & Transfer' : 'Move Funds & Transfer';
  String get transferHeroSub => isId
      ? 'Pilih dompet sendiri untuk pindah saldo, atau pilih kontak tujuan.'
      : 'Pick your own wallet to move funds, or choose a saved contact.';
  String get spending => isId ? 'Pengeluaran' : 'Spending';
  String get transactions => isId ? 'Transaksi' : 'Transactions';
  String get searchTransactions => isId ? 'Cari transaksi...' : 'Search transactions...';
  String get noTransactions => isId ? 'Belum ada transaksi' : 'No transactions yet';
  String get filterAll => isId ? 'Semua' : 'All';
  String get filterExpense => isId ? 'Keluar' : 'Expense';
  String get filterIncome => isId ? 'Masuk' : 'Income';
  String get filterTransfer => isId ? 'Transfer' : 'Transfer';
  String get sortNewest => isId ? 'Terbaru' : 'Newest';
  String get sortHighest => isId ? 'Terbesar' : 'Highest';

  // Cards / Wallets
  String get cards => isId ? 'Kartu' : 'Cards';
  String get addWallet => isId ? '+ Kartu' : '+ Add Card';
  String get activeLabel => isId ? 'aktif' : 'active';
  String get limitLabel => isId ? 'batas' : 'limit';
  String get freeze => isId ? 'Bekukan' : 'Freeze';
  String get unfreeze => isId ? 'Aktifkan' : 'Unfreeze';
  String get frozenBadge => isId ? 'DIBEKUKAN' : 'FROZEN';
  String get details => isId ? 'Detail' : 'Details';
  String get settings => isId ? 'Pengaturan' : 'Settings';
  String get includedInTotal => isId ? 'Hitung di Total Saldo' : 'Include in Total Balance';
  String get monthlyBudget => isId ? 'Batas Bulanan' : 'Monthly Limit';
  String get cardLabel => isId ? 'Nama Kartu / Kantong' : 'Card / Wallet Name';
  String get initialBalance => isId ? 'Saldo Awal' : 'Initial Balance';
  String get lastFourDigits => isId ? '4 Digit Terakhir' : 'Last 4 Digits';
  String get selectColor => isId ? 'Warna Tema' : 'Color Theme';
  String get createWallet => isId ? 'Buat Kartu' : 'Create Wallet';
  String get saveChanges => isId ? 'Simpan Perubahan' : 'Save Changes';
  String get deleteCard => isId ? 'Hapus Kartu' : 'Delete Card';

  // Recipients
  String get recipients => isId ? 'Penerima' : 'Recipients';
  String get add => isId ? 'Tambah' : 'Add';
  String get allTab => isId ? 'Semua' : 'All';
  String get myAccountsTab => isId ? 'Rekening Saya' : 'My accounts';
  String get searchContacts => isId ? 'Cari nama atau bank...' : 'Search name or bank...';
  String get addRecipientTitle => isId ? 'Tambah Penerima Baru' : 'Add New Recipient';
  String get fullName => isId ? 'Nama Lengkap' : 'Full Name';
  String get handleLabel => isId ? 'Handle (@username)' : 'Handle (@username)';
  String get bankName => isId ? 'Nama Bank / E-Wallet' : 'Bank / Wallet Name';

  // Send / Request Calculator Sheet
  String get available => isId ? 'Tersedia' : 'Available';
  String get insufficientBalance => isId ? 'Saldo tidak mencukupi' : 'Insufficient balance';
  String get cardFrozenWarning => isId ? 'Kartu dibekukan — pilih kartu lain' : 'Card is frozen — select another card';
  String get swipeRightToConfirm => isId ? 'Geser kanan untuk konfirmasi' : 'Swipe right to confirm';
  String get swipeRightToSave => isId ? 'Geser kanan untuk simpan' : 'Swipe right to save';
  String get swipeRightToTransfer => isId ? 'Geser kanan untuk transfer' : 'Swipe right to transfer';
  String get releaseToConfirm => isId ? 'Lepas untuk simpan!' : 'Release to save!';
  String get releaseToTransfer => isId ? 'Lepas untuk transfer!' : 'Release to transfer!';
  String get chooseWallet => isId ? 'Pilih Kartu Sumber' : 'Select Source Card';
  String get addNoteHint => isId ? 'Tambah catatan (opsional)...' : 'Add note (optional)...';

  // Success Screen
  String sentTo(String name) => isId ? 'Transfer ke $name' : 'Transferred to $name';
  String requestedFrom(String name) => isId ? 'Transfer dari $name' : 'Received from $name';
  String transferredTo(String name) => isId ? 'Dipindahkan ke $name' : 'Transferred to $name';
  String topUpLogged(String name) => isId ? 'Top up $name dicatat' : '$name topped up';
  String get cashExpenseLogged => isId ? 'Pengeluaran dicatat' : 'Expense recorded';
  String get cashIncomeLogged => isId ? 'Pemasukan dicatat' : 'Income recorded';
  String get tapAnywhereToClose => isId ? 'Ketuk di mana saja untuk menutup' : 'Tap anywhere to close';

  // Insights & Money Management
  String get insightsTitle => isId ? 'Analitik & Anggaran' : 'Insights';
  String get periodWeekly => isId ? 'Mingguan' : 'Weekly';
  String get periodMonthly => isId ? 'Bulanan' : 'Monthly';
  String get periodYearly => isId ? 'Tahunan' : 'Yearly';
  String get spendingBreakdown => isId ? 'Rincian Pengeluaran' : 'Spending Breakdown';
  String get spendingByCard => isId ? 'Pengeluaran per Kartu' : 'Spending by Card';
  String get budgetLimits => isId ? 'Batas Anggaran Kartu' : 'Card Budget Limits';
  String get quickCashLogging => isId ? 'Catat Tunai Cepat' : 'Quick Cash Logging';
  String get logCashExpense => isId ? 'Catat Keluar' : 'Cash Expense';
  String get logCashIncome => isId ? 'Catat Masuk' : 'Cash Income';
  String get exportData => isId ? 'Ekspor Laporan' : 'Export Report';
  String get exportCsv => isId ? 'Unduh CSV' : 'Export CSV';
  String get exportPdf => isId ? 'Unduh PDF' : 'Export PDF';
  String get budgetWarning80 => isId ? 'Mendekati batas (80%+)' : 'Nearing limit (80%+)';
  String get budgetExceeded100 => isId ? 'Melebihi batas (100%+)' : 'Limit exceeded (100%+)';

  // Profile, Settings, Security & Notifications
  String get profileSettings => isId ? 'Profil & Pengaturan' : 'Profile & Settings';
  String get language => isId ? 'Bahasa' : 'Language';
  String get currency => isId ? 'Mata Uang Utama' : 'Primary Currency';
  String get security => isId ? 'Keamanan' : 'Security';
  String get pinLock => isId ? 'Kunci PIN 6-Digit' : '6-Digit PIN Lock';
  String get biometricLock => isId ? 'Biometrik (Sidik Jari / Face ID)' : 'Biometrics (Fingerprint / Face ID)';
  String get enterPin => isId ? 'Masukkan PIN 6 Digit' : 'Enter 6-Digit PIN';
  String get createPin => isId ? 'Buat PIN 6 Digit' : 'Create 6-Digit PIN';
  String get confirmPin => isId ? 'Konfirmasi PIN 6 Digit' : 'Confirm 6-Digit PIN';
  String get wrongPin => isId ? 'PIN salah, coba lagi' : 'Incorrect PIN, try again';
  String get notifications => isId ? 'Notifikasi' : 'Notifications';
  String get upcomingBills => isId ? 'Tagihan Mendatang' : 'Upcoming Bills';
  String get budgetAlerts => isId ? 'Peringatan Anggaran' : 'Budget Alerts';
  String get noAlerts => isId ? 'Semua anggaran dalam batas aman' : 'All card budgets are healthy';
  String get transactionDetails => isId ? 'Detail Transaksi' : 'Transaction Details';
  String get editTransaction => isId ? 'Edit Transaksi' : 'Edit Transaction';
  String get deleteTransaction => isId ? 'Hapus Transaksi' : 'Delete Transaction';
  String get category => isId ? 'Kategori' : 'Category';
  String get note => isId ? 'Catatan' : 'Note';
  String get cancel => isId ? 'Batal' : 'Cancel';
  String get close => isId ? 'Tutup' : 'Close';
  String get delete => isId ? 'Hapus' : 'Delete';
  String get save => isId ? 'Simpan' : 'Save';

  // Phase 3: Cloud Sync & Backup
  String get cloudSync => isId ? 'Sinkronisasi Cloud' : 'Cloud Sync & Backup';
  String get cloudSyncSubtitle => isId
      ? 'Sinkronkan data terenkripsi antar perangkat via Supabase'
      : 'Sync encrypted data across devices via Supabase';
  String get syncNow => isId ? 'Sinkronkan Sekarang' : 'Sync Now';
  String get syncing => isId ? 'Menyinkronkan...' : 'Syncing...';
  String get synced => isId ? 'Tersinkronisasi' : 'Synced';
  String get offlineMode => isId ? 'Mode Offline (Tersimpan Lokal)' : 'Offline Mode (Saved Locally)';
  String get notConfigured => isId ? 'Belum Dikonfigurasi' : 'Not Configured';
  String get signIn => isId ? 'Masuk' : 'Sign In';
  String get signUp => isId ? 'Daftar Akun' : 'Create Account';
  String get signOut => isId ? 'Keluar' : 'Sign Out';
  String get supabaseUrlLabel => isId ? 'Supabase Project URL (HTTPS)' : 'Supabase Project URL (HTTPS)';
  String get supabaseKeyLabel => isId ? 'Supabase Anon Key' : 'Supabase Anon Key';
  String get connectCloud => isId ? 'Hubungkan Supabase' : 'Connect Supabase';

  // Phase 3: Recurring Bills
  String get recurringBills => isId ? 'Tagihan Berulang' : 'Recurring Bills';
  String get recurringSubtitle => isId
      ? 'Kelola langganan & auto-catat tagihan bulanan'
      : 'Manage subscriptions & auto-post monthly bills';
  String get addBill => isId ? '+ Tagihan' : '+ Add Bill';
  String get billTitle => isId ? 'Nama Tagihan / Langganan' : 'Bill / Subscription Name';
  String get dueDayLabel => isId ? 'Tanggal Jatuh Tempo (1-28)' : 'Due Day of Month (1-28)';
  String get autoPostLabel => isId ? 'Auto-Catat Saat Jatuh Tempo' : 'Auto-Post on Due Date';
  String get payNow => isId ? 'Bayar' : 'Pay Now';
  String get paidThisMonth => isId ? 'Lunas bulan ini' : 'Paid this month';
  String dueInDays(int days) => days == 0
      ? (isId ? 'Jatuh tempo hari ini' : 'Due today')
      : (isId ? 'Dalam $days hari' : 'Due in $days days');
  String get monthlyCommitment => isId ? 'Komitmen Bulanan' : 'Monthly Commitment';
  String get manageBills => isId ? 'Kelola' : 'Manage';

  // v1.2: Auth / Login with Google
  String get welcomeToAstralith =>
      isId ? 'Kelola uangmu\nsecepat gestur.' : 'Move money at\nthe speed of gesture.';
  String get loginSubtitle => isId
      ? 'Masuk dengan akun Google atau email untuk menyinkronkan kartu dan transaksimu.'
      : 'Sign in with Google or email to unlock your color-coded wallets and instant calculator.';
  String get continueWithGoogle =>
      isId ? 'Lanjutkan dengan Google' : 'Continue with Google';
  String get orContinueWithEmail =>
      isId ? 'atau lanjutkan dengan email' : 'or continue with email';
  String get emailAddress => isId ? 'Alamat Email' : 'Email Address';
  String get password => isId ? 'Kata Sandi' : 'Password';
  String get continueAsGuest =>
      isId ? 'Coba Tampilan Demo' : 'Try Demo Mode';
  String get tryDemoMode => isId ? 'Coba Tampilan Demo' : 'Try Demo Mode';
  String get demoModeActive =>
      isId ? 'Mode Demo · Data contoh' : 'Demo Mode · Sample data';
  String get exitDemoAndSignIn =>
      isId ? 'Masuk / Daftar' : 'Sign In';
  String get exitDemoMode => isId ? 'Keluar Mode Demo' : 'Exit Demo Mode';
  String get signOutAccount => isId ? 'Keluar dari Akun' : 'Sign Out';
  String get googlePickerTitle =>
      isId ? 'Pilih Akun Google' : 'Choose a Google Account';
  String get googlePickerSubtitle => isId
      ? 'Masuk langsung ke Astralith menggunakan identitas Google Anda'
      : 'Sign in directly to Astralith with your Google identity';
  String get invalidEmailOrPass => isId
      ? 'Masukkan email valid & kata sandi minimal 6 karakter'
      : 'Enter a valid email & password (min 6 characters)';
  String get connectedViaGoogle =>
      isId ? 'Terhubung dengan Google' : 'Connected with Google';
  String get pressBackAgainToExit => isId
      ? 'Tekan kembali sekali lagi untuk keluar'
      : 'Press back again to exit Astralith';
  String get totalIncome => isId ? 'Pemasukan' : 'Income';
  String get netCashflow => isId ? 'Arus Kas Bersih' : 'Net Flow';
  String get tapCategoryHint =>
      isId ? 'Ketuk kategori untuk detail' : 'Tap a category to inspect';

  // v1.6: Welcome Page & Working Notification Center
  String get welcomeHeroTitle => isId
      ? 'Keuangan modern\ndalam satu gestur.'
      : 'Modern finance\nin one gesture.';
  String get welcomeHeroSubtitle => isId
      ? 'Atur kartu 3D, hitung transaksi instan, dan pantau anggaran secara real-time.'
      : 'Organize 3D wallet cards, calculate expenses inline, and track budgets offline-first.';
  String get getStarted => isId ? 'Mulai Sekarang' : 'Get Started';
  String get welcomeFeatWallets => isId ? 'Kartu 3D' : '3D Wallets';
  String get welcomeFeatCalc => isId ? 'Kalkulator' : 'Inline Calc';
  String get welcomeFeatVault => isId ? 'Terenkripsi' : 'Encrypted';
  String get markAllRead => isId ? 'Tandai dibaca' : 'Mark all read';
  String get allCaughtUp => isId ? 'Semua notifikasi sudah dibaca' : 'You are all caught up';
  String get recentActivity => isId ? 'Aktivitas Terbaru' : 'Recent Activity';
  String get billPaidSuccess => isId ? 'Tagihan berhasil dicatat!' : 'Bill paid & logged!';
  String get quickSend => isId ? 'Kirim' : 'Send';

  // v1.9: Profile Photo & Instant Google Sync
  String get changePhoto => isId ? 'Ganti Foto Profil' : 'Change Profile Photo';
  String get chooseFromGallery => isId ? 'Pilih dari Galeri' : 'Choose from Gallery';
  String get takePhoto => isId ? 'Ambil dari Kamera' : 'Take a Photo';
  String get removePhoto => isId ? 'Hapus Foto Profil' : 'Remove Photo';
  String get editProfile => isId ? 'Ubah Nama Profil' : 'Edit Display Name';
  String get photoUpdated => isId ? 'Foto profil diperbarui' : 'Profile photo updated';
  String get syncedWithGoogle => isId ? 'Tersinkron dengan Google' : 'Synced with Google';
  String get googleSyncReady =>
      isId ? 'Akun Google tersinkron otomatis' : 'Google account synced automatically';

  // v1.10: Local Backup (No Supabase Needed) & Supabase Management
  String get localBackupTitle =>
      isId ? 'Backup Lokal (Tanpa Supabase)' : 'Local Backup (No Supabase Needed)';
  String get localBackupDesc => isId
      ? 'Semua data sudah tersimpan terenkripsi di HP. Ekspor file .json untuk cadangan ke Google Drive / SDCard tanpa perlu Supabase.'
      : 'All data is already encrypted locally on device. Export a .json backup to Google Drive / storage without needing Supabase.';
  String get exportBackup => isId ? 'Ekspor Backup' : 'Export Backup';
  String get restoreBackup => isId ? 'Pulihkan' : 'Restore';
  String get pasteBackupHint => isId
      ? 'Tempel isi file astralith_backup.json di sini...'
      : 'Paste contents of astralith_backup.json here...';
  String get backupRestored =>
      isId ? 'Backup berhasil dipulihkan!' : 'Backup restored successfully!';
  String get invalidBackup =>
      isId ? 'Format JSON backup tidak valid' : 'Invalid backup JSON format';
  String get optionalSupabase =>
      isId ? 'Supabase Cloud (Opsional)' : 'Supabase Cloud (Optional)';
  String get disconnectSupabase =>
      isId ? 'Putuskan Supabase' : 'Disconnect Supabase';

  // v1.11: Astralith Glass Wallet
  String get pullToExpandCards =>
      isId ? 'Ketuk / tarik ke bawah untuk semua kartu' : 'Tap or pull down to expand all cards';
  String get collapseWallet => isId ? 'Dompet' : 'Wallet';
  String get expandStack => isId ? 'Semua Kartu' : 'All Cards';
  String get limitAction => isId ? 'Batas' : 'Limit';
  String get tapCardToInspect =>
      isId ? 'Ketuk kartu untuk aksi cepat' : 'Tap any peeking card for quick actions';

  // v1.14: Real Money Management Send/Request + Cloud Restore
  String get quickExpenseTitle =>
      isId ? 'Catat Pengeluaran Langsung' : 'Log Expense Directly';
  String get quickExpenseSub =>
      isId ? 'Makan, belanja, tagihan, transport, dll.' : 'Food, shopping, bills, transport, etc.';
  String get quickIncomeTitle =>
      isId ? 'Catat Pemasukan Langsung' : 'Log Income Directly';
  String get quickIncomeSub =>
      isId ? 'Gaji, freelance, bonus, penjualan, dll.' : 'Salary, freelance, bonus, sales, etc.';
  String get contactsAndTargets =>
      isId ? 'Kontak & Tujuan' : 'Contacts';
  String get noContactsYet => isId
      ? 'Belum ada kontak tersimpan.\nKetuk Tambah di kanan atas untuk menyimpan tujuan transfer.'
      : 'No saved contacts yet.\nTap Add at the top right to save a transfer contact.';
  String get txTitleHint =>
      isId ? 'Nama transaksi (mis. Makan siang, Gaji)...' : 'Transaction title (e.g. Lunch, Salary)...';
  String get restoreFromCloud =>
      isId ? 'Ambil Data dari Cloud' : 'Restore from Cloud';
  String get pushToCloud =>
      isId ? 'Simpan Data HP ke Cloud' : 'Sync Device to Cloud';

  // v1.15: Real Supabase Auth, JSON File Picker Restore & Clean Reset
  String get pickJsonFromPhone =>
      isId ? 'Pilih File .json dari Ponsel' : 'Pick .json File from Phone';
  String get orPasteJson =>
      isId ? 'Atau tempel teks JSON manual' : 'Or paste JSON text manually';
  String get emailConfirmRequired => isId
      ? 'Akun terdaftar! Buka email kamu lalu klik link verifikasi, kemudian tekan Masuk.'
      : 'Account created! Check your email inbox, tap the verification link, then Sign In.';
  String get googleOAuthRedirected => isId
      ? 'Selesaikan login Google di browser, kamu akan otomatis kembali ke Astralith.'
      : 'Finish Google sign-in in your browser; you will return to Astralith automatically.';
  String get wipeAllDataTitle =>
      isId ? 'Bersihkan Semua Data' : 'Clear & Reset All Data';
  String get wipeAllDataConfirm => isId
      ? 'Hapus semua transaksi, dompet, kontak, dan tagihan di HP dan Supabase Cloud? Tindakan ini tidak bisa dibatalkan.'
      : 'Delete all transactions, wallets, contacts, and bills on this device and Supabase Cloud? This cannot be undone.';
  String get dataClearedSuccess =>
      isId ? 'Semua data berhasil dibersihkan!' : 'All data cleared cleanly!';
  String get resetNow => isId ? 'Bersihkan Sekarang' : 'Clear Now';

  // v1.16: In-App Auto-Updater
  String get appUpdates => isId ? 'Pembaruan Aplikasi' : 'App Updates';
  String get checkForUpdates => isId ? 'Cek Pembaruan' : 'Check for Updates';
  String get checkingUpdates =>
      isId ? 'Memeriksa versi terbaru...' : 'Checking for latest version...';
  String get updateAvailable =>
      isId ? 'Pembaruan Tersedia' : 'Update Available';
  String get upToDateTitle =>
      isId ? 'Sudah Versi Terbaru' : 'You Are Up to Date';
  String get upToDateDesc => isId
      ? 'Astralith kamu sudah menggunakan versi terbaru.'
      : 'Your Astralith app is already on the latest version.';
  String get updateUnavailableDesc => isId
      ? 'Belum ada feed rilis publik yang terdeteksi. Pastikan koneksi internet aktif atau tabel app_releases sudah disiapkan di Supabase.'
      : 'No public release feed detected yet. Check your internet connection or configure app_releases in Supabase.';
  String get downloadAndInstall =>
      isId ? 'Unduh & Pasang Sekarang' : 'Download & Install Now';
  String get downloadingUpdate =>
      isId ? 'Mengunduh pembaruan...' : 'Downloading update...';
  String get openInBrowser =>
      isId ? 'Unduh via Browser' : 'Open in Browser';
  String get later => isId ? 'Nanti Saja' : 'Later';
  String get whatsNew => isId ? 'Apa yang Baru' : "What's New";
  String get installPermissionNeeded => isId
      ? 'Aktifkan izin "Pasang aplikasi tidak dikenal" untuk Astralith di Pengaturan, lalu ketuk Unduh & Pasang sekali lagi.'
      : 'Enable "Install unknown apps" permission for Astralith in Settings, then tap Download & Install again.';
  String get installerLaunched => isId
      ? 'Installer Android dibuka — ketuk Update/Pasang untuk menyelesaikan.'
      : 'Android installer launched — tap Update/Install to finish.';

  // v2.0: Privacy Policy, Permanent Account Deletion, OCR Scanner, Goals, Debts, Reminders
  String get privacyPolicy =>
      isId ? 'Kebijakan Privasi & Ketentuan' : 'Privacy Policy & Terms';
  String get deleteAccountPermanently =>
      isId ? 'Hapus Akun Permanen' : 'Delete Account Permanently';
  String get deleteAccountWarning => isId
      ? 'Seluruh akun, dompet, transaksi, target tabungan, utang/piutang di HP & Supabase akan dihapus permanen. Ketik HAPUS untuk melanjutkan.'
      : 'Your account and all wallets, transactions, goals, and debts on device & Supabase will be permanently deleted. Type DELETE to confirm.';
  String get deleteConfirmKeyword => isId ? 'HAPUS' : 'DELETE';
  String get accountDeletedSuccess =>
      isId ? 'Akun berhasil dihapus secara permanen.' : 'Account permanently deleted.';
  String get deletingAccountProgress =>
      isId ? 'Menghapus akun & seluruh data...' : 'Deleting account & all data...';
  String get deleteAccountFailedTitle =>
      isId ? 'Gagal Menghapus Akun' : 'Account Deletion Failed';
  String get forgotPassword =>
      isId ? 'Lupa kata sandi?' : 'Forgot password?';
  String get forgotPasswordTitle =>
      isId ? 'Reset Kata Sandi' : 'Reset Password';
  String get forgotPasswordSubtitle => isId
      ? 'Masukkan email akunmu. Kami akan mengirim tautan reset kata sandi langsung ke inbox-mu.'
      : 'Enter your account email and we will send a password reset link to your inbox.';
  String get sendResetLink =>
      isId ? 'Kirim Tautan Reset' : 'Send Reset Link';
  String get resetLinkSent => isId
      ? 'Tautan reset kata sandi sudah dikirim ke emailmu. Cek inbox atau folder spam.'
      : 'Password reset link sent to your email. Check your inbox or spam folder.';
  String get createNewPasswordTitle =>
      isId ? 'Buat Kata Sandi Baru' : 'Create New Password';
  String get createNewPasswordSubtitle => isId
      ? 'Masukkan kata sandi baru minimal 8 karakter dengan kombinasi huruf dan angka.'
      : 'Enter a new password with at least 8 characters including letters and numbers.';
  String get changePassword => isId ? 'Ubah Kata Sandi' : 'Change Password';
  String get currentPassword =>
      isId ? 'Kata sandi saat ini' : 'Current password';
  String get newPassword => isId ? 'Kata sandi baru' : 'New password';
  String get confirmNewPassword =>
      isId ? 'Ulangi kata sandi baru' : 'Confirm new password';
  String get saveNewPassword =>
      isId ? 'Simpan Kata Sandi Baru' : 'Save New Password';
  String get passwordUpdatedSuccess => isId
      ? 'Kata sandi berhasil diperbarui!'
      : 'Password updated successfully!';
  String get passwordMismatch => isId
      ? 'Konfirmasi kata sandi tidak cocok.'
      : 'Password confirmation does not match.';
  String get passwordWeakRule => isId
      ? 'Kata sandi baru minimal 8 karakter dan wajib mengandung huruf & angka.'
      : 'New password must be at least 8 characters and include letters & numbers.';
  String get cancelDownload => isId ? 'Batalkan Unduhan' : 'Cancel Download';
  String get retryDownload => isId ? 'Coba Unduh Ulang' : 'Retry Download';
  String get scanReceipt => isId ? 'Scan Struk Otomatis' : 'Scan Receipt (OCR)';
  String get scanReceiptShort => isId ? 'Scan Struk' : 'Scan';
  String get scanReceiptSubtitle => isId
      ? 'Foto struk belanja untuk isi nominal & toko otomatis (100% offline)'
      : 'Snap a receipt to auto-fill merchant & total (100% on-device)';
  String get scanningReceipt =>
      isId ? 'Membaca teks struk...' : 'Reading receipt text...';
  String get savingsGoals => isId ? 'Target Tabungan' : 'Savings Goals';
  String get savingsGoalsShort => isId ? 'Target' : 'Goals';
  String get addSavingsGoal => isId ? 'Tambah Target' : 'Add Goal';
  String get noSavingsGoalsYet => isId
      ? 'Belum ada target tabungan.\nBuat kantong impian untuk dana darurat, gadget, atau liburan!'
      : 'No savings goals yet.\nCreate a goal for your emergency fund, gear, or travel!';
  String get debtsAndLoans => isId ? 'Utang & Piutang' : 'Debts & Loans';
  String get debtsShort => isId ? 'Utang' : 'Debts';
  String get addDebtRecord => isId ? 'Catat Utang/Piutang' : 'Add Record';
  String get myDebts => isId ? 'Utang Saya' : 'I Owe';
  String get owedToMe => isId ? 'Piutang' : 'Owed to Me';
  String get smartReminders =>
      isId ? 'Pengingat Harian' : 'Daily Smart Reminders';
  String get smartRemindersDesc => isId
      ? 'Ingatkan catat pengeluaran setiap hari'
      : 'Remind to log daily expenses';
  String get testNotification => isId ? 'Tes Notifikasi' : 'Test Alert';
  String get reminderTime => isId ? 'Jam Pengingat' : 'Reminder Time';
  String get financialTools => isId ? 'Alat Keuangan' : 'Financial Tools';
  String activeGoalsCount(int n) =>
      isId ? (n == 0 ? 'Belum ada target' : '$n target aktif') : (n == 0 ? 'No goals yet' : '$n active');
  String activeDebtsCount(int n) =>
      isId ? (n == 0 ? 'Semua lunas' : '$n belum lunas') : (n == 0 ? 'All settled' : '$n unpaid');

  // v2.2.0: Interactive First-Time App Tutorial
  String get appTutorialTitle =>
      isId ? 'Panduan Penggunaan' : 'App Guide & Tutorial';
  String get appTutorialSubtitle => isId
      ? 'Lihat tur interaktif cara pakai Astralith'
      : 'Replay interactive Astralith walkthrough';

  // v2.2.2: Home Pull-to-Refresh
  String get homeRefreshed =>
      isId ? 'Beranda diperbarui' : 'Dashboard refreshed';
  String get homeSyncedRefresh =>
      isId ? 'Beranda & Cloud tersinkronisasi' : 'Synced & refreshed';

  // v2.2.3: Localized Transaction & Recurring Bill Category Names
  /// Translates canonical stored category keys (e.g. 'Food & Dining') into
  /// Bahasa Indonesia when [isId] is true, while keeping canonical keys in DB.
  String categoryLabel(String rawCategory) {
    final trimmed = rawCategory.trim();
    if (!isId) return trimmed.isEmpty ? 'General' : trimmed;
    return switch (trimmed.toLowerCase()) {
      'food & dining' => 'Makanan & Minuman',
      'transport' => 'Transportasi',
      'shopping' => 'Belanja',
      'utilities' => 'Listrik & Tagihan',
      'tech & gear' => 'Teknologi & Internet',
      'subscriptions' => 'Langganan',
      'health' => 'Kesehatan',
      'travel' => 'Perjalanan',
      'transfer' => 'Transfer',
      'freelance' => 'Freelance & Jasa',
      'cash' => 'Tunai',
      'income' => 'Pemasukan',
      'salary' => 'Gaji',
      'savings' => 'Tabungan',
      'emergency' => 'Dana Darurat',
      'debt & loan' => 'Utang & Piutang',
      'entertainment' => 'Hiburan',
      'education' => 'Pendidikan',
      'bills' => 'Tagihan',
      'groceries' => 'Kebutuhan Harian',
      'general' || '' => 'Umum',
      _ => trimmed,
    };
  }

  // v2.3.0: Developer Announcements
  String get developerAnnouncements =>
      isId ? 'Info & Pengumuman' : 'Announcements';
}
