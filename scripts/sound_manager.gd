extends Node
const RATE = 24000
# Oscillator, sweep from/to Hz, amplitude, duration, onset, attack, decay, sustain, release.
enum { SINE, STRING, STEEL, AIR, PINK, EMBER, PLASMA, GALE, BELL, PULSE }
const PATCHES = {
	"sword":[[AIR,620,5800,0.6,0.145,0,0.033],[STEEL,2820,1940,0.21,0.24,0.042],[BELL,4610,4480,0.1,0.14,0.059]],
	"ignite":[[SINE,71,190,0.22,0.25],[EMBER,340,3000,0.62,0.68,0,0.09],[PINK,95,670,0.37,0.48,0.09]],
	"dash":[[AIR,4800,250,0.7,0.18,0,0.02],[SINE,670,62,0.25,0.16],[AIR,1500,60,0.45,0.16,0.038]],
	"slash":[[AIR,480,6800,0.56,0.092],[STEEL,3370,1740,0.18,0.091,0.017],[STRING,580,136,0.24,0.078]],
	"inferno":[[SINE,144,33,0.51,0.54],[PINK,1200,75,0.68,0.61],[EMBER,3700,410,0.51,0.9,0.042]],
	"scythe":[[PINK,190,830,0.59,0.45,0,0.12],[SINE,175,49,0.39,0.39,0,0.075],[AIR,1180,140,0.39,0.26,0.098],[STEEL,405,258,0.11,0.26,0.14]],
	"spin":[[GALE,1450,210,0.74,0.58,0,0.04],[STRING,315,71,0.19,0.49],[AIR,700,3700,0.48,0.21,0.27]],
	"veil":[[PINK,1100,150,0.41,0.62,0,0.13],[BELL,673,152,0.17,0.69,0,0.19],[SINE,186,43,0.23,0.76,0.04,0.13]],
	"staff":[[BELL,440,1320,0.21,0.23],[SINE,1900,410,0.13,0.19],[BELL,1568,1568,0.19,0.46,0.047],[BELL,2352,2352,0.095,0.44,0.115],[BELL,1568,1568,0.055,0.39,0.205]],
	"blast":[[PLASMA,423,65,0.26,0.53],[SINE,190,44,0.4,0.55],[BELL,1490,350,0.16,0.64,0.046],[AIR,5100,239,0.45,0.48]],
	"beam":[[SINE,65,52,0.26,2.8,0,0.06,0.35,0.89,0.14],[PLASMA,118,132,0.24,2.8,0,0.025,0.27,0.75,0.105],[GALE,5100,2800,0.31,2.8,0,0.09,0.43,0.77,0.12],[SINE,1700,469,0.15,0.23]],
	"bow":[[STRING,390,157,0.33,0.17],[BELL,2270,2010,0.14,0.075],[AIR,5100,800,0.39,0.21,0.023,0.032],[SINE,1760,661,0.085,0.145,0.031]],
	"burn":[[EMBER,4400,500,0.59,0.37],[SINE,169,48,0.33,0.29],[AIR,1620,145,0.4,0.28,0.012]],
	"nova":[[STRING,632,144,0.28,0.32],[STRING,847,201,0.26,0.24,0.046],[AIR,6710,670,0.63,0.41,0.067],[SINE,158,34,0.42,0.6,0.077],[EMBER,4900,240,0.79,0.92,0.081,0.042]],
	"turret":[[PULSE,661,288,0.13,0.074],[STRING,956,375,0.17,0.108,0.014],[AIR,4400,1260,0.34,0.13,0.025]],
	"hit":[[SINE,211,49,0.45,0.128],[AIR,3100,370,0.37,0.059],[PINK,460,63,0.36,0.106]],
	"death":[[PULSE,229,44,0.19,0.29],[PINK,890,102,0.45,0.34],[SINE,126,29,0.25,0.43,0.02]],
	"level":[[STRING,392,392,0.23,0.32],[STRING,494,494,0.22,0.32,0.09],[STRING,587,587,0.24,0.36,0.18],[BELL,784,784,0.27,0.62,0.29],[BELL,1175,1175,0.15,0.52,0.32]],
	"chest":[[PINK,680,171,0.55,0.23],[STRING,224,480,0.18,0.14],[BELL,988,988,0.16,0.33,0.14],[BELL,1480,1480,0.18,0.41,0.21]],
	"drink":[[SINE,245,670,0.25,0.096],[SINE,308,790,0.21,0.115,0.084],[PINK,300,890,0.22,0.27],[SINE,476,933,0.19,0.122,0.19]],
	"wind":[[GALE,510,1184,0.62,3,0,0.15,0.26,0.93,0.2],[PINK,266,112,0.46,3,0,0.08,0.31,0.86,0.24],[SINE,79,57,0.19,3,0,0.15,0.55,0.82,0.19]],
	"xp":[[BELL,1319,1323,0.16,0.245],[SINE,1977,1977,0.105,0.21,0.011],[BELL,2638,2643,0.045,0.16,0.019]],
	"quest":[[BELL,523,523,0.22,0.44],[BELL,659,659,0.21,0.43,0.12],[BELL,784,784,0.18,0.49,0.23],[STRING,1047,1047,0.19,0.67,0.35],[SINE,262,262,0.16,0.71,0.34]],
	"equip":[[STEEL,1900,1650,0.24,0.073],[STEEL,1120,1010,0.24,0.16,0.069],[PINK,1750,165,0.53,0.104,0.075]],
	"trade":[[BELL,1865,1865,0.19,0.16],[STEEL,2100,2060,0.09,0.086,0.056],[BELL,2794,2794,0.15,0.26,0.103]]
}
const ANVIL = [[SINE,188,64,0.52,0.13,0,0.003],[PINK,810,210,0.35,0.066],
		[STEEL,1104,1030,0.33,0.27,0.004],[BELL,2281,2260,0.14,0.47,0.009],
		[BELL,3387,3380,0.06,0.29,0.011],[STEEL,944,931,0.10,0.26,0.081]]
const GRASS_LAYERS = [[PINK,570,100,0.43,0.115,0,0.009],[SINE,125,61,0.13,0.085,0,0.006],
	[AIR,1900,450,0.19,0.11,0.018,0.014],[AIR,2400,480,0.12,0.078,0.049,0.009]]
const GRASS_COUNT := 3
const STONE_COUNT := 6
const STEP_DB := -9.5
const HEARING_RADIUS := 290.0
static var bank := {}
var active := {}
var rng := RandomNumberGenerator.new()
var melody := 0

func _ready():
	rng.seed = 98615
	if bank.is_empty():
		for key in PATCHES:
			bank[key] = synth(PATCHES[key])
		for variant in GRASS_COUNT:
			bank["grass"+str(variant)] = synth(GRASS_LAYERS)
		for variant in STONE_COUNT:
			var dry := stone_contact()
			bank["stone"+str(variant)] = to_wave(dry)
			bank["cave"+str(variant)] = to_wave(cave_reflections(dry))
		bank["anvil"] = synth(ANVIL)
	rng.randomize()

# Two cascaded band-pass sections soften the edges of the grit spectrum.
# The unfiltered excitation is never mixed into the output.
func sole_texture(samples: int,center: float) -> PackedFloat32Array:
	var noise := PackedFloat32Array()
	noise.resize(samples)
	for i in samples:
		noise[i] = rng.randf_range(-1.0,1.0)
	var omega := TAU*center/RATE
	var alpha := sin(omega)/(2.0*0.8)
	var b := alpha/(1.0+alpha)
	var a1 := -2.0*cos(omega)/(1.0+alpha)
	var a2 := (1.0-alpha)/(1.0+alpha)
	for stage in 2:
		var x1 := 0.0
		var x2 := 0.0
		var y1 := 0.0
		var y2 := 0.0
		for i in samples:
			var x := noise[i]
			var y := b*(x-x2)-a1*y1-a2*y2
			noise[i] = y
			x2 = x1
			x1 = x
			y2 = y1
			y1 = y
	return noise

func stone_contact() -> PackedFloat32Array:
	var high := rng.randf_range(158.0,180.0)
	var low := rng.randf_range(110.0,119.0)
	var decay := rng.randf_range(0.025,0.035)
	var contact := rng.randf_range(0.030,0.039)
	var delay := rng.randf_range(0.008,0.014)
	var pressure := rng.randf_range(0.27,0.39)
	var count := roundi(0.072*RATE)
	var mix := sole_texture(count,rng.randf_range(1300.0,1540.0))
	var phase := 0.0
	for i in count:
		var t := float(i)/RATE
		phase += TAU*(low+(high-low)*exp(-t/0.009))/RATE
		var heel := smoothstep(0.0,0.0035,t)*exp(-t/decay)*(1.0-smoothstep(0.032,0.071,t))
		var u := clampf((t-delay)/contact,0.0,1.0)
		var sole := smoothstep(0.0,0.10,u)*(1.0-smoothstep(0.18,1.0,u))
		# The sole settles a little later than the initial heel contact.
		sole *= 0.68+0.32*cos(TAU*1.6*(u-0.14))
		mix[i] = 0.255*heel*sin(phase)+pressure*sole*mix[i]
	return mix

func cave_reflections(dry: PackedFloat32Array) -> PackedFloat32Array:
	var wet := dry.duplicate()
	wet.resize(dry.size()+roundi(0.095*RATE))
	# Separate taps from the dry sample, never from each other's tails.
	for tap in [[0.045,0.16,1350.0],[0.095,0.085,820.0]]:
		var offset := roundi(tap[0]*RATE)
		var factor := 1.0-exp(-TAU*tap[2]/RATE)
		var muted := 0.0
		for i in dry.size():
			muted += factor*(dry[i]-muted)
			wet[offset+i] += muted*tap[1]
	return wet

func synth(layers: Array) -> AudioStreamWAV:
	var mix := PackedFloat32Array()
	for layer in layers:
		add_voice(mix,layer)
	return to_wave(mix)

func to_wave(mix: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(mix.size()*2)
	for i in mix.size():
		bytes.encode_s16(2*i,roundi(28700*tanh(mix[i])))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	return wave

func add_voice(mix: PackedFloat32Array,p: Array):
	var mode: int = p[0]
	var length: float = p[4]
	var offset := roundi(p[5]*RATE) if p.size()>5 else 0
	var attack: float = p[6] if p.size()>6 else 0.002
	var decay: float = p[7] if p.size()>7 else length*0.34
	var sustain: float = p[8] if p.size()>8 else 0.31
	var release: float = p[9] if p.size()>9 else length-attack-decay
	var count := roundi(length*RATE)
	if mix.size()<offset+count:
		mix.resize(offset+count)
	var low := 0.0
	var pink := 0.0
	var slow := 0.0
	var phase := 0.0
	var gain: float = p[3]
	for i in count:
		var t := float(i)/RATE
		var u := t/length
		var env := minf(1,t/attack)*lerpf(1,sustain,clampf((t-attack)/decay,0,1))*minf(1,(length-t)/release)
		var freq := lerpf(p[1],p[2],1-(1-u)*(1-u))
		phase += TAU*freq/RATE
		var value := sin(phase)
		match mode:
			STRING: value = (value+0.52*sin(phase*2.01)+0.3*sin(phase*3.02))*0.66
			STEEL: value = (value+0.67*sin(phase*1.423)+0.47*sin(phase*2.197))*0.61
			BELL: value = (value+0.37*sin(phase*2.005)*exp(-11*t)+0.2*sin(phase*3.05))*0.78
			PULSE: value = signf(value)*0.55+value*0.45
			PLASMA: value = (sin(phase+1.45*sin(phase*4.03))+0.28*sin(phase*8.1))*(0.71+0.26*sin(t*152))
			AIR,PINK,GALE,EMBER:
				var white := rng.randf_range(-1,1)
				low += (white-low)*minf(0.96,TAU*freq/RATE)
				pink = 0.972*pink+0.157*white
				slow = 0.997*slow+0.045*white
				value = low*0.69+pink*0.51+slow*0.39
				if mode==AIR:
					value = (low-0.29*pink)*0.87
				if mode==GALE:
					value *= 0.63+0.36*sin(t*31+sin(t*4))
				if mode==EMBER:
					value = value*0.58+white*0.53*pow(maxf(0,sin(phase*0.087)),10)
		mix[offset+i] += gain*value*env

func play(key: String):
	if not active.has(key):
		var voice := AudioStreamPlayer.new()
		voice.bus = "SFX"
		voice.stream = bank[key]
		voice.max_polyphony = 5 if key in ["xp","slash","bow"] else 1
		if key in ["level","drink","trade","equip","quest","xp","anvil"]:
			voice.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(voice)
		active[key] = voice
	var sound: AudioStreamPlayer = active[key]
	if key in ["hit","death","burn"] and sound.playing and sound.get_playback_position()<0.055:
		return
	if key=="xp":
		sound.pitch_scale = [1.0,1.122,1.26,1.498,1.682][melody%5]
		melody += 1
	else:
		sound.pitch_scale = 1.0 if key in ["beam","wind","level","quest"] else rng.randf_range(0.94,1.06)
	sound.play()

func stop_loops():
	for key in ["beam","wind"]:
		if active.has(key):
			active[key].stop()

func footstep(voice: AudioStreamPlayer,surface: String,distance: float=-1.0):
	# Each avatar owns a separate voice. Two simultaneous steps cannot cut
	# one another off or change the other player's gain.
	var gain := 1.0
	if distance>=0:
		if distance>=HEARING_RADIUS:
			return
		gain = 0.48*pow(1.0-distance/HEARING_RADIUS,1.5)
	var count := GRASS_COUNT if surface=="grass" else STONE_COUNT
	var variant := rng.randi_range(0,count-1)
	if voice.stream==bank[surface+str(variant)]:
		variant = (variant+rng.randi_range(1,count-1))%count
	voice.stream = bank[surface+str(variant)]
	voice.pitch_scale = rng.randf_range(0.93,1.07)
	voice.volume_db = linear_to_db(maxf(0.0001,gain))+STEP_DB+rng.randf_range(-1.5,1.0)
	voice.play()
