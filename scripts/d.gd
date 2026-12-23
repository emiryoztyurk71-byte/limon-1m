class_name D
## Oyunun tüm denge değerleri burada.

const VERSION := "1.2.0"
const PORT := 24545
const GUESTS := 2   # host dışında katılabilen
const LIMON := 0
const KARPUZ := 1
const GOLD_ODDS := 2000

const FRUIT := [
	{name = "limon", title = "LİMON", juice = "limonata", total = 1000000, n = 256, cell = 0.3, layer = 0.25,
		radius = 36.0, cx = 0.0, price = 1.0, weight = 1, r = 0.17, goal = 50000, div = 1},
	{name = "karpuz", title = "KARPUZ", juice = "karpuz suyu", total = 250000, n = 160, cell = 0.6, layer = 0.5,
		radius = 45.0, cx = 135.0, price = 12.0, weight = 5, r = 0.34, goal = 12500, div = 5},
]

const BASKET := [10, 25, 60, 150, 400, 1000, 2500]
const HAND := [1, 2, 3, 5]
const SHOVEL := [0, 8, 16, 32, 64]
const VAC := [0, 50, 110, 220, 450]
const SHOES := [1.0, 1.15, 1.3, 1.5]
const RECIPE := [1.0, 1.3, 1.7, 2.2, 3.0, 4.0]
const HITS := [3, 2, 1]
const PRESS := [0, 5, 20, 70, 220, 600]
const ORDER := [3, 10, 30, 90, 250, 600, 1500]
const SPAWN := [3.6, 3.2, 2.8, 2.5, 2.2, 2.0, 1.8]
const AUTO := [0, 40, 100, 220, 500]

## grup, ad, açıklama, her seviyenin fiyatı
const UP := {
	basket = ["Toplama", "Sepet", "Tek seferde daha çok meyve taşı", [20, 120, 600, 2500, 9000, 30000]],
	hand = ["Toplama", "Çevik eller", "Her tıkta daha çok meyve al", [30, 250, 1500]],
	shovel = ["Toplama", "Kürek", "Dağı kaz, meyveleri topluca al", [150, 900, 4000, 15000]],
	vac = ["Toplama", "Vakum", "Basılı tut, dağı içine çek", [3000, 9000, 28000, 90000]],
	shoes = ["Toplama", "Koşu ayakkabısı", "Daha hızlı koş", [80, 700, 4000]],
	recipe = ["Satış", "Gizli tarif", "Her bardak daha pahalıya satılır", [100, 800, 4000, 16000, 60000]],
	press0 = ["Limon", "Elektrikli sıkacak", "Limonları kendi kendine sıkar", [200, 1500, 6000, 20000, 70000]],
	stand0 = ["Limon", "Limonata arabası", "Müşteriler daha sık gelir, daha çok ister", [60, 400, 2000, 8000, 25000, 80000]],
	seller0 = ["Limon", "Satıcı", "Müşterilere senin yerine satar", [500]],
	auto0 = ["Limon", "Toplayıcı dronlar", "Sen yokken dağı eritir", [25000, 40000, 100000, 250000]],
	land = ["Karpuz", "Karpuz arazisi", "Yeni dağ: 250.000 karpuz", [30000]],
	tokmak = ["Karpuz", "Tokmak", "Karpuzu daha az vuruşta kır; son seviye vakumu karpuza açar", [12000, 45000]],
	press1 = ["Karpuz", "Karpuz presi", "Karpuzları kendi kendine sıkar", [8000, 20000, 60000, 180000, 500000]],
	stand1 = ["Karpuz", "Karpuz arabası", "Daha çok müşteri, daha büyük sipariş", [5000, 15000, 40000, 120000, 300000, 700000]],
	seller1 = ["Karpuz", "Karpuz satıcısı", "Karpuz tezgâhına bakar", [15000]],
	auto1 = ["Karpuz", "Ağır yük dronları", "Karpuz dağını eritir", [250000, 400000, 800000, 1500000]],
}

static func press_pos(s: int) -> Vector3: return Vector3(FRUIT[s].cx - 4.0, 0, FRUIT[s].radius + 9.0)
static func kiosk_pos(s: int) -> Vector3: return Vector3(FRUIT[s].cx + 9.0, 0, FRUIT[s].radius + 9.0)
static func stand_pos(s: int) -> Vector3: return Vector3(FRUIT[s].cx + 2.0, 0, 64.0)
static func travel_pos(s: int) -> Vector3: return Vector3(FRUIT[s].cx - 13.0, 0, FRUIT[s].radius + 13.0)
static func spawn_pos(s: int) -> Vector3: return Vector3(FRUIT[s].cx + 2.0, 0.2, FRUIT[s].radius + 12.0)
const GATE := Vector3(62, 0, 58)

static func num(v: float) -> String:
	var s := str(int(absf(v)))
	var o := ""
	while s.length() > 3:
		o = "." + s.right(3) + o
		s = s.left(-3)
	return ("-" if v < 0 else "") + s + o
