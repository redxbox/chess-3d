extends RefCounted
## Every user-facing string of the new interface, in English and Persian.

static var lang := "en"

const EN := {
	"app_title": "Chess 3D", "tagline": "Offline • No ads • Hand-sculpted set",
	"card_continue": "Continue", "card_continue_sub": "Pick up where you left off",
	"res_win": "Victory", "res_loss": "Defeat", "res_draw": "Draw", "res_white": "White wins", "res_black": "Black wins", "res_moves": "Moves played: %d", "res_review": "Review game",
	"card_ai": "Play the Computer", "card_ai_sub": "Four levels, from relaxed to ruthless",
	"card_local": "Two Players", "card_local_sub": "Pass and play on one device",
	"card_themes": "Boards & Pieces", "card_themes_sub": "Swipe through every style",
	"card_archive": "Game Archive", "card_archive_sub": "Replay and export your games",
	"card_settings": "Settings", "card_settings_sub": "Sound, graphics, language, accessibility",
	"card_learn": "How to Play", "card_learn_sub": "Rules, controls and credits",
	"play": "Play", "open": "Open", "start": "Start game", "apply": "Apply", "resume": "Resume",
	"new_game": "New game", "resign": "Resign", "analyze": "Analyze game", "main_menu": "Main menu",
	"settings": "Settings", "close": "Close", "back": "Back",
	"match_setup": "New game", "theme_title": "Theme", "difficulty": "Difficulty", "play_as": "Play as",
	"white": "White", "black": "Black", "random": "Random",
	"easy": "Easy", "medium": "Medium", "hard": "Hard", "professional": "Pro",
	"easy_hint": "Makes human mistakes", "medium_hint": "A solid club player",
	"hard_hint": "Punishes every slip", "professional_hint": "Thinks deeply, plays sharp",
	"sound": "Sound effects", "music": "Music", "vibration": "Vibration",
	"graphics": "Graphics", "graphics_hint": "Auto adapts to keep the game smooth",
	"auto": "Auto", "low": "Low", "high": "High", "show_fps": "Show frame rate",
	"time": "Time", "time_off": "Off", "time_off_hint": "No clock: take as long as you like",
	"time_hint": "%d minutes per side", "time_hint_inc": "%d minutes per side, plus %d seconds per move",
	"language": "Language", "accessibility": "Accessibility", "general": "General", "help": "Help",
	"contrast": "High contrast board", "colorblind": "Colourblind palette", "motion": "Reduce motion",
	"coordinates": "Board coordinates", "large_text": "Large text", "board_rotate": "Turn the board by dragging", "board_rotate_hint": "Off keeps the board still while you play",
	"how_to_play": "How to play", "about": "About & licences",
	"report_row": "Error report", "report_hint": "Copies the log of the last session, to send when the game closed unexpectedly", "copy_report": "Copy", "report_copied": "Copied",
	"crash_notice": "The game closed unexpectedly last time. Copy the error report and send it to the developer. It is also in Settings.",
	"you": "You", "computer": "Computer", "player_white": "White", "player_black": "Black",
	"status_your_move": "Your move", "status_thinking": "Thinking…", "status_check": "Check!",
	"status_white": "White to move", "status_black": "Black to move",
	"boards": "Boards", "pieces": "Pieces", "in_use": "In use", "styles": "Boards & Pieces",
	"hint": "Hint", "undo": "Undo", "view": "View", "moves": "Moves", "menu": "Menu",
	"paused": "Game menu", "choose_style": "Choose your board and pieces", "done": "Done", "styles_row": "Boards & pieces", "no_moves": "No moves yet",
}

const FA := {
	"app_title": "شطرنج سه‌بعدی", "tagline": "آفلاین • بدون تبلیغ • مهره‌های مجسمه‌سازی‌شده",
	"card_continue": "ادامه بازی", "card_continue_sub": "از همان جایی که ماندید",
	"res_win": "پیروزی", "res_loss": "شکست", "res_draw": "مساوی", "res_white": "سفید برد", "res_black": "سیاه برد", "res_moves": "تعداد حرکت: %d", "res_review": "مرور بازی",
	"card_ai": "بازی با کامپیوتر", "card_ai_sub": "چهار سطح، از آرام تا بی‌رحم",
	"card_local": "دو نفره", "card_local_sub": "روی یک گوشی، نوبتی",
	"card_themes": "صفحه و مهره", "card_themes_sub": "همه سبک‌ها را ورق بزنید",
	"card_archive": "آرشیو بازی‌ها", "card_archive_sub": "بازی‌ها را مرور و خروجی بگیرید",
	"card_settings": "تنظیمات", "card_settings_sub": "صدا، گرافیک، زبان، دسترسی‌پذیری",
	"card_learn": "آموزش", "card_learn_sub": "قوانین، کنترل‌ها و اعتبارها",
	"play": "بازی", "open": "باز کردن", "start": "شروع بازی", "apply": "اعمال", "resume": "ادامه",
	"new_game": "بازی جدید", "resign": "تسلیم", "analyze": "تحلیل بازی", "main_menu": "منوی اصلی",
	"settings": "تنظیمات", "close": "بستن", "back": "بازگشت",
	"match_setup": "بازی جدید", "theme_title": "تم", "difficulty": "سطح سختی", "play_as": "بازی با",
	"white": "سفید", "black": "سیاه", "random": "تصادفی",
	"easy": "آسان", "medium": "متوسط", "hard": "سخت", "professional": "حرفه‌ای",
	"easy_hint": "مثل یک تازه‌کار اشتباه می‌کند", "medium_hint": "یک بازیکن باشگاهی خوب",
	"hard_hint": "هیچ اشتباهی را نمی‌بخشد", "professional_hint": "عمیق فکر می‌کند، تیز بازی می‌کند",
	"sound": "جلوه‌های صوتی", "music": "موسیقی", "vibration": "لرزش",
	"graphics": "گرافیک", "graphics_hint": "حالت خودکار برای روان ماندن بازی تنظیم می‌شود",
	"auto": "خودکار", "low": "کم", "high": "زیاد", "show_fps": "نمایش فریم‌ریت",
	"time": "زمان", "time_off": "خاموش", "time_off_hint": "بدون ساعت؛ هر قدر می‌خواهید فکر کنید",
	"time_hint": "%d دقیقه برای هر طرف", "time_hint_inc": "%d دقیقه برای هر طرف، به‌اضافهٔ %d ثانیه برای هر حرکت",
	"language": "زبان", "accessibility": "دسترسی‌پذیری", "general": "عمومی", "help": "راهنما",
	"contrast": "کنتراست بالای صفحه", "colorblind": "رنگ‌بندی مخصوص کوررنگی", "motion": "کاهش حرکت",
	"coordinates": "مختصات صفحه", "large_text": "متن بزرگ", "board_rotate": "چرخاندن تخته با کشیدن", "board_rotate_hint": "خاموش باشد تخته هنگام بازی ثابت می‌ماند",
	"how_to_play": "آموزش بازی", "about": "درباره و مجوزها",
	"report_row": "گزارش خطا", "report_hint": "لاگ جلسهٔ قبل را کپی می‌کند؛ اگر بازی ناگهان بسته شد برای ما بفرستید", "copy_report": "کپی", "report_copied": "کپی شد",
	"crash_notice": "بازی دفعهٔ قبل ناگهان بسته شد. گزارش خطا را کپی کنید و برای سازنده بفرستید. در تنظیمات هم هست.",
	"you": "شما", "computer": "کامپیوتر", "player_white": "سفید", "player_black": "سیاه",
	"status_your_move": "نوبت شما", "status_thinking": "در حال فکر…", "status_check": "کیش!",
	"status_white": "نوبت سفید", "status_black": "نوبت سیاه",
	"boards": "صفحه‌ها", "pieces": "مهره‌ها", "in_use": "در حال استفاده", "styles": "صفحه و مهره",
	"hint": "راهنما", "undo": "برگشت", "view": "دید", "moves": "حرکت‌ها", "menu": "منو",
	"paused": "منوی بازی", "choose_style": "صفحه و مهره‌های خود را انتخاب کنید", "done": "تأیید", "styles_row": "صفحه و مهره", "no_moves": "هنوز حرکتی انجام نشده",
}


static func t(key: String) -> String:
	var table: Dictionary = FA if lang == "fa" else EN
	return String(table.get(key, EN.get(key, key)))


## Persian digits when the interface is in Persian (۳+۲), Latin otherwise.
static func digits(text: String) -> String:
	if lang != "fa":
		return text
	var out := ""
	for ch in text:
		var code := ch.unicode_at(0)
		out += char(0x06F0 + code - 48) if code >= 48 and code <= 57 else ch
	return out


static func rtl() -> bool:
	return lang == "fa"
