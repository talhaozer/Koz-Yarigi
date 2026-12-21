extends RefCounted

const BOOKS = ["Kızıl Alev","Gölge","Bilgelik","Doğa","Yıldırım","Kadim Zırh","Ölüm","Gelgit"]
const GEMS = ["Yakut","Safir","Zümrüt","Karanlık Elmas"]
const TINT = ["ef4333","9053d2","3396ee","44bf6a","ffc32d","a8b9cd","b82669","1fc9c8","ff274b","248aff","12db8d","8946d2"]
const SIGILS = [
	["0001000","0011000","0011100","0111101","1111111","1101011","0110110"],
	["0000000","0011100","0101010","1100011","0101010","0011100","0000000"],
	["0011100","0100010","0101010","0011100","0001000","0001000","0001110"],
	["0000111","0011111","0111011","0110110","0101100","0011000","0100000"],
	["0001110","0011100","0111000","1111111","0001110","0011100","0110000"],
	["1111111","1001001","1001001","1011101","0101010","0011100","0001000"],
	["0011100","0111110","1111111","1001001","1111111","0111110","0101010"],
	["0001000","0011100","0110110","1100011","1000011","1100111","0111110"]]
const CUTS = [
	["...23332...","..3555542..",".354444432.","25433333342","34322222233","23211111232",".232111232.","..2321232..","...23232...","....232....",".....2....."],
	["..2333332..",".245545432.","23444344332","34222222243","34211111243","33211111233","33211111233","23222222232",".233333332.","..2222222..","..........."],
	["....232....","...34543...","..3554432..",".354433332.","25433322232","34322211123","23222111132",".232211132.","..2322232..","...23332...","....222...."],
	["...........",".233333332.","34554344432","25433433242","33322222333",".242111232.","..2321122..","...23232...","....232....",".....2.....","..........."]]
static var cache := {}

static func color(id: int) -> Color:
	return Color(TINT[id])

static func icon(id: int) -> Texture2D:
	if cache.has(id):
		return cache[id]
	var im := Image.create(16,16,false,Image.FORMAT_RGBA8)
	var c := color(id)
	var ink := Color("0e0b1e")
	if id<8:
		im.fill_rect(Rect2i(1,1,14,15),ink)
		im.fill_rect(Rect2i(2,2,12,13),c.darkened(0.56))
		im.fill_rect(Rect2i(3,12,11,2),Color("d9ab78"))
		im.fill_rect(Rect2i(4,12,10,1),Color("ffedb9"))
		im.fill_rect(Rect2i(10,12,2,4),c)
		im.fill_rect(Rect2i(2,1,12,11),c.darkened(0.32))
		im.fill_rect(Rect2i(4,1,10,10),c)
		im.fill_rect(Rect2i(4,1,10,1),c.lightened(0.5))
		im.fill_rect(Rect2i(5,2,8,9),c.darkened(0.28))
		for y in [2,9]:
			im.fill_rect(Rect2i(2,y,2,1),Color("ffe597"))
		for y in 7:
			for x in 7:
				if SIGILS[id][y][x]=="1":
					im.set_pixel(x+6,y+3,Color("fff6cb") if id!=4 else Color("522349"))
	else:
		var palette := [ink,c.darkened(0.7),c.darkened(0.4),c,c.lightened(0.52),Color.WHITE]
		for border in [true,false]:
			for y in 11:
				for x in 11:
					var key: String = CUTS[id-8][y][x]
					if key==".":
						continue
					if border:
						im.fill_rect(Rect2i(x+2,y+2,3,3),ink)
					else:
						im.set_pixel(x+3,y+3,palette[int(key)])
		im.fill_rect(Rect2i(5,2,1,5),Color.WHITE)
		im.fill_rect(Rect2i(3,4,5,1),Color.WHITE)
	cache[id] = ImageTexture.create_from_image(im)
	return cache[id]
