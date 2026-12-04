-- The hotel booking app's tables. PostgreSQL runs this file once, when the database is first created.
-- Rooms owns the rooms table and Reservations owns the reservations table, so there is no foreign key
-- between them: each module keeps its own data (L03).

-- P09 Step 7: bron qoidasi PostgreSQL ning o'zida.
-- btree_gist GiST indeksga oddiy tenglikni (room WITH =) oraliq tekshiruvi (&&) yonida saqlash imkonini beradi.
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- Katalog: mehmonxonalar, xonalar va restoranlar (Rooms moduli). Matnlar kalit sifatida saqlanadi
-- (category, amenities, beds, room type); ilova ularni tanlangan tilga o'giradi. Tavsif 4 tilda (jsonb).
CREATE TABLE hotels (
    id             text PRIMARY KEY,
    name           text NOT NULL,
    region         text NOT NULL,            -- tashkent, samarkand, khorezm ... (14 hudud)
    city           text NOT NULL,            -- tashkent, khiva, amirsoy ...
    category       text NOT NULL CHECK (category IN ('city', 'heritage', 'ski', 'beach', 'nature')),
    address        text NOT NULL,
    stars          smallint NOT NULL CHECK (stars BETWEEN 1 AND 5),
    rating         numeric(3,1) NOT NULL CHECK (rating BETWEEN 0 AND 10),
    reviews        integer NOT NULL DEFAULT 0,
    description    jsonb NOT NULL,           -- {"uz": ..., "en": ..., "ru": ..., "ko": ...}
    amenities      text[] NOT NULL DEFAULT '{}',
    images         text[] NOT NULL DEFAULT '{}',
    latitude       double precision NOT NULL,
    longitude      double precision NOT NULL,
    check_in_time  text NOT NULL DEFAULT '14:00',
    check_out_time text NOT NULL DEFAULT '12:00'
);

CREATE TABLE rooms (
    number     text PRIMARY KEY,
    type       text NOT NULL,
    -- P12c: qabulxona xonani ishdan chiqqan deb belgilaydi (yorilgan quvur); saga oxirgi qadamda so'raydi.
    in_service boolean NOT NULL DEFAULT true,
    -- Katalog: narx EUR da (ilova tanlangan valyutaga o'giradi), sig'im, karavot kaliti, qulayliklar.
    hotel_id        text NOT NULL REFERENCES hotels (id),
    price_per_night numeric(10,2) NOT NULL CHECK (price_per_night > 0),
    capacity        smallint NOT NULL CHECK (capacity BETWEEN 1 AND 12),
    beds            text NOT NULL,
    size_m2         smallint NOT NULL,
    amenities       text[] NOT NULL DEFAULT '{}',
    images          text[] NOT NULL DEFAULT '{}'
);

CREATE TABLE restaurants (
    id            text PRIMARY KEY,
    name          text NOT NULL,
    region        text NOT NULL,
    city          text NOT NULL,
    cuisine       text NOT NULL,              -- uzbek, european, korean, fish ...
    price_level   smallint NOT NULL CHECK (price_level BETWEEN 1 AND 4),
    rating        numeric(3,1) NOT NULL,
    reviews       integer NOT NULL DEFAULT 0,
    hotel_id      text REFERENCES hotels (id),
    address       text NOT NULL,
    opening_hours text NOT NULL,
    image         text NOT NULL,
    latitude      double precision NOT NULL,
    longitude     double precision NOT NULL
);

CREATE TABLE reservations (
    id          text PRIMARY KEY,   -- R101, R102 ...: a second R101 is refused
    guest_name  text NOT NULL,
    guest_email text NOT NULL,
    guest_phone text,
    adults      smallint NOT NULL DEFAULT 1 CHECK (adults >= 1),
    children    smallint NOT NULL DEFAULT 0 CHECK (children >= 0),
    created_at  timestamptz NOT NULL DEFAULT now(),
    room        text NOT NULL,
    check_in    date NOT NULL,
    check_out   date NOT NULL,
    -- P12c: Pending: saga hali depozit olmoqda, xona ushlab turilgan.
    status      text NOT NULL CHECK (status IN ('Pending', 'Confirmed', 'Cancelled')),
    -- P12c Step 5: mehmonning maxsus so'rovi va har bir mashina uchun bitta hisoblagich ({"A": 1, "B": 1}).
    special_request text CHECK (char_length(special_request) BETWEEN 1 AND 200),
    version     jsonb NOT NULL DEFAULT '{}',
    CHECK (check_out > check_in),

    CONSTRAINT reservations_no_overlap EXCLUDE USING gist (
        room WITH =,
        daterange(check_in, check_out, '[)') WITH &&
    ) WHERE (status IN ('Pending', 'Confirmed'))
);

-- P09 Step 1: id lar shu yerdan olinadi, qatorlarni sanashdan emas.
-- nextval bir vaqtda ishlayotgan ikki tranzaksiyaga ham bir xil raqamni bermaydi.
CREATE SEQUENCE reservation_ids START 101;

INSERT INTO hotels (id, name, region, city, category, address, stars, rating, reviews, description, amenities, images, latitude, longitude) VALUES
  ('mikas-tashkent-city', 'Mikas Hotel Tashkent City', 'tashkent', 'tashkent', 'city', 'Amir Temur ko''chasi 15, Toshkent', 5, 9.1, 1384,
   '{"uz": "Toshkent markazidagi besh yulduzli mehmonxona: tomdagi basseyn, spa, ikki restoran va biznes markaz.", "en": "Five-star hotel in central Tashkent with a rooftop pool, spa, two restaurants and a business centre.", "ru": "Пятизвёздочный отель в центре Ташкента: бассейн на крыше, спа, два ресторана и бизнес-центр.", "ko": "타슈켄트 중심의 5성급 호텔로 루프톱 수영장, 스파, 레스토랑 두 곳과 비즈니스 센터를 갖추고 있습니다."}'::jsonb,
   ARRAY['wifi', 'pool', 'spa', 'gym', 'restaurant', 'airport_transfer', 'parking', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1561501900-3701fa6a0864?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1715966743489-0ac1138420a5?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?auto=format&fit=crop&w=1600&q=80']::text[], 41.3111, 69.2797),
  ('mikas-tashkent-chorsu', 'Mikas Boutique Chorsu', 'tashkent', 'tashkent', 'heritage', 'Chorsu bozori yonida, Toshkent', 4, 8.8, 640,
   '{"uz": "Eski shahar va Chorsu bozori yonidagi butik mehmonxona: milliy naqshlar, hovli va tomdagi choyxona.", "en": "Boutique hotel by the old town and Chorsu Bazaar, with traditional ornament, a courtyard and a rooftop tea house.", "ru": "Бутик-отель у старого города и базара Чорсу: национальные орнаменты, двор и чайхана на крыше.", "ko": "구시가지와 초르수 바자르 옆의 부티크 호텔로 전통 문양, 안뜰, 루프톱 찻집이 있습니다."}'::jsonb,
   ARRAY['wifi', 'breakfast', 'restaurant', 'terrace', 'tours', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1622021109028-8ba1d5374161?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261799672-2469a6c4c6f3?auto=format&fit=crop&w=1600&q=80']::text[], 41.3264, 69.2353),
  ('mikas-amirsoy', 'Mikas Amirsoy Ski Resort', 'tashkent_region', 'amirsoy', 'ski', 'Amirsoy tog'' kurorti, Bo''stonliq tumani', 5, 9.3, 870,
   '{"uz": "Toshkentdan 65 km: chang''i yo''lagi yonidagi kurort, ski-pass, sauna va kamin yonidagi oqshomlar.", "en": "65 km from Tashkent: a ski-in resort with lift passes, sauna and evenings by the fireplace.", "ru": "65 км от Ташкента: курорт у самой трассы, ски-пасс, сауна и вечера у камина.", "ko": "타슈켄트에서 65km, 슬로프 바로 옆 리조트로 리프트권, 사우나, 벽난로 저녁을 즐길 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'ski_storage', 'ski_pass', 'spa', 'sauna', 'restaurant', 'fireplace', 'parking']::text[],
   ARRAY['https://images.unsplash.com/photo-1762746445663-67887f9183d0?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1773618769230-90b467b439fc?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1781458378182-0d946f4988cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1706794543262-a013701e070c?auto=format&fit=crop&w=1600&q=80']::text[], 41.4889, 69.9361),
  ('mikas-chimgan', 'Mikas Chimgan Lodge', 'tashkent_region', 'chimgan', 'ski', 'Chimyon, Bo''stonliq tumani', 4, 8.7, 512,
   '{"uz": "Chimyon tog''lari bag''ridagi yog''och lodj: chang''i, qor-ko''chki va yozda tog'' sayohatlari.", "en": "Wooden lodge at the foot of the Chimgan mountains: skiing in winter, hiking in summer.", "ru": "Деревянный лодж у подножия Чимгана: лыжи зимой и горные походы летом.", "ko": "침간 산자락의 목조 롯지로 겨울엔 스키, 여름엔 트레킹을 즐길 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'ski_storage', 'restaurant', 'sauna', 'parking', 'fireplace']::text[],
   ARRAY['https://images.unsplash.com/photo-1550503736-c1a2c9033c03?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1546706442-373624e9c90b?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1515767513519-e50caaf922e3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1768931707546-f3f59d5b25bd?auto=format&fit=crop&w=1600&q=80']::text[], 41.5363, 70.0153),
  ('mikas-charvak', 'Mikas Charvak Beach Resort', 'tashkent_region', 'charvak', 'beach', 'Chorvoq suv ombori qirg''og''i, Bo''stonliq', 4, 8.9, 734,
   '{"uz": "Chorvoq suv omborining shaxsiy plyaji: qum, kater, oilaviy kottejlar va tog'' manzarasi.", "en": "A private beach on the Charvak reservoir: sand, boat trips, family cottages and mountain views.", "ru": "Собственный пляж на Чарвакском водохранилище: песок, катера, семейные коттеджи и вид на горы.", "ko": "차르박 저수지의 전용 해변으로 모래사장, 보트 투어, 가족용 코티지와 산 전망을 즐길 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'beach', 'pool', 'restaurant', 'boat', 'parking', 'kids']::text[],
   ARRAY['https://images.unsplash.com/photo-1623064696935-0898cae58292?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1591571045777-2d9123845ef7?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782392487710-38efdf25e93c?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1584132967334-10e028bd69f7?auto=format&fit=crop&w=1600&q=80']::text[], 41.6352, 69.994),
  ('mikas-registan', 'Mikas Registan Palace', 'samarkand', 'samarkand', 'heritage', 'Registon ko''chasi 4, Samarqand', 5, 9.4, 962,
   '{"uz": "Registon maydonidan 400 metr: sharqona hovli, bog''dagi basseyn va Registon gumbazlari ko''rinadigan xonalar.", "en": "400 m from Registan Square: an oriental courtyard, a garden pool and rooms overlooking the domes.", "ru": "В 400 м от Регистана: восточный двор, бассейн в саду и номера с видом на купола.", "ko": "레기스탄 광장에서 400m, 동양식 안뜰과 정원 수영장, 돔이 보이는 객실을 갖추고 있습니다."}'::jsonb,
   ARRAY['wifi', 'pool', 'restaurant', 'breakfast', 'garden', 'tours', 'airport_transfer']::text[],
   ARRAY['https://images.unsplash.com/photo-1763144967763-2a8a98cb8431?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261799672-2469a6c4c6f3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1727445231749-421ec9a87ffe?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1445019980597-93fa8acb246c?auto=format&fit=crop&w=1600&q=80']::text[], 39.6547, 66.9758),
  ('mikas-samarkand-garden', 'Mikas Samarkand Garden', 'samarkand', 'samarkand', 'city', 'Universitet xiyoboni 12, Samarqand', 4, 8.6, 455,
   '{"uz": "Yangi shahardagi bog''li mehmonxona: basseyn, fitnes zal va Go''ri Amirga 10 daqiqa.", "en": "Garden hotel in the new city with a pool and gym, 10 minutes from Gur-e-Amir.", "ru": "Отель с садом в новом городе: бассейн, фитнес и 10 минут до Гур-Эмира.", "ko": "신시가지의 정원 호텔로 수영장과 피트니스가 있으며 구르 에미르까지 10분입니다."}'::jsonb,
   ARRAY['wifi', 'pool', 'restaurant', 'gym', 'parking', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1733586092622-1b3201e802a5?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1585403842962-4af1e160ee18?auto=format&fit=crop&w=1600&q=80']::text[], 39.6526, 66.9566),
  ('mikas-bukhara', 'Mikas Bukhara Old Town', 'bukhara', 'bukhara', 'heritage', 'Labi Hovuz yonida, Buxoro', 4, 9.2, 611,
   '{"uz": "Labi Hovuzdan 2 daqiqa: tiklangan savdogar uyi, o''ymakor shiftlar va tomdagi choyxona.", "en": "Two minutes from Lyabi-Hauz: a restored merchant house with carved ceilings and a rooftop tea house.", "ru": "В двух минутах от Ляби-Хауза: отреставрированный дом купца, резные потолки и чайхана на крыше.", "ko": "랴비 하우즈에서 2분, 조각 천장과 루프톱 찻집이 있는 복원된 상인의 집입니다."}'::jsonb,
   ARRAY['wifi', 'breakfast', 'terrace', 'courtyard', 'ac', 'tours']::text[],
   ARRAY['https://images.unsplash.com/photo-1744873332014-24b94790f4ac?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80']::text[], 39.7742, 64.4192),
  ('mikas-khiva', 'Mikas Ichan Kala Inn', 'khorezm', 'khiva', 'heritage', 'Ichan Qal''a, Pahlavon Mahmud ko''chasi 7, Xiva', 4, 8.9, 418,
   '{"uz": "Ichan Qal''a devorlari ichida: Kalta Minorga 3 daqiqa, tomdan quyosh botishi.", "en": "Inside the walls of Itchan Kala: 3 minutes to Kalta Minor, sunsets from the roof.", "ru": "Внутри стен Ичан-Калы: 3 минуты до Кальта-Минора, закаты с крыши.", "ko": "이찬 칼라 성벽 안에 있으며 칼타 미노르까지 3분, 옥상에서 석양을 볼 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'breakfast', 'terrace', 'ac', 'bike']::text[],
   ARRAY['https://images.unsplash.com/photo-1744177312163-30c3c053fe53?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80']::text[], 41.3783, 60.3639),
  ('mikas-urgench', 'Mikas Urganch Plaza', 'khorezm', 'urgench', 'city', 'Al-Xorazmiy ko''chasi 25, Urganch', 4, 8.4, 233,
   '{"uz": "Urganch markazida, aeroportdan 10 daqiqa: Xivaga sayohatlar uchun qulay boshlang''ich nuqta.", "en": "Central Urgench, 10 minutes from the airport: a handy base for trips to Khiva.", "ru": "Центр Ургенча, 10 минут от аэропорта: удобная база для поездок в Хиву.", "ko": "우르겐치 중심, 공항에서 10분 거리로 히바 여행의 편리한 거점입니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'gym', 'parking', 'airport_transfer', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1600&q=80']::text[], 41.55, 60.6333),
  ('mikas-andijan', 'Mikas Andijon', 'andijan', 'andijan', 'city', 'Navoiy shoh ko''chasi 30, Andijon', 4, 8.5, 301,
   '{"uz": "Farg''ona vodiysining sharqiy darvozasi: Bobur bog''iga yaqin, basseyn va milliy taomlar.", "en": "The eastern gate of the Fergana Valley, near Babur Park, with a pool and national cuisine.", "ru": "Восточные ворота Ферганской долины: рядом парк Бабура, бассейн и национальная кухня.", "ko": "페르가나 계곡의 동쪽 관문으로 바부르 공원 근처에 수영장과 전통 음식을 갖추고 있습니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'pool', 'parking', 'breakfast', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1610641818989-c2051b5e2cfd?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80']::text[], 40.7821, 72.3442),
  ('mikas-fergana', 'Mikas Farg‘ona Park', 'fergana', 'fergana', 'city', 'Al-Farg''oniy ko''chasi 8, Farg''ona', 4, 8.6, 278,
   '{"uz": "Shahar bog''i yonidagi tinch mehmonxona: spa, bog'' va Marg''ilon ipak fabrikasiga ekskursiyalar.", "en": "A quiet hotel by the city park with a spa, garden and tours to the Margilan silk factory.", "ru": "Тихий отель у городского парка: спа, сад и экскурсии на шёлковую фабрику Маргилана.", "ko": "시립 공원 옆 조용한 호텔로 스파, 정원, 마르길란 실크 공장 투어를 제공합니다."}'::jsonb,
   ARRAY['wifi', 'garden', 'restaurant', 'spa', 'parking', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80']::text[], 40.3864, 71.7864),
  ('mikas-kokand', 'Mikas Qo‘qon Heritage', 'fergana', 'kokand', 'heritage', 'Xudoyorxon saroyi yonida, Qo''qon', 3, 8.3, 140,
   '{"uz": "Xudoyorxon saroyiga 5 daqiqa: hovlili oilaviy mehmonxona va Qo''qon halvosi bilan nonushta.", "en": "Five minutes from Khudayar Khan''s palace: a family-run courtyard hotel with Kokand halva at breakfast.", "ru": "5 минут до дворца Худояр-хана: семейный отель с двором и кокандской халвой на завтрак.", "ko": "후다야르 칸 궁전에서 5분, 안뜰이 있는 가족 운영 호텔로 아침에 코칸드 할바가 나옵니다."}'::jsonb,
   ARRAY['wifi', 'breakfast', 'courtyard', 'ac', 'tours']::text[],
   ARRAY['https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261799672-2469a6c4c6f3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80']::text[], 40.5286, 70.9425),
  ('mikas-namangan', 'Mikas Namangan Gardens', 'namangan', 'namangan', 'city', 'Boburshoh ko''chasi 5, Namangan', 4, 8.4, 190,
   '{"uz": "Gullar shahri Namanganda: bog''li hovli, oilaviy xonalar va Afsonalar vodiysi bog''iga yaqin.", "en": "In Namangan, the city of flowers: a garden courtyard, family rooms and the Afsonalar park nearby.", "ru": "В Намангане, городе цветов: сад во дворе, семейные номера и парк Афсоналар рядом.", "ko": "꽃의 도시 나망간에 있으며 정원 안뜰과 가족실, 인근의 아프소날라르 공원이 있습니다."}'::jsonb,
   ARRAY['wifi', 'garden', 'restaurant', 'parking', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80']::text[], 40.9983, 71.6726),
  ('mikas-shahrisabz', 'Mikas Shahrisabz', 'kashkadarya', 'shahrisabz', 'heritage', 'Oqsaroy yonida, Shahrisabz', 4, 8.5, 160,
   '{"uz": "Amir Temur vatanida, Oqsaroy xarobalariga 3 daqiqa: tog'' manzarali terassa.", "en": "In Amir Timur''s birthplace, 3 minutes from the Ak-Saray ruins, with a mountain-view terrace.", "ru": "На родине Амира Тимура, в 3 минутах от руин Ак-Сарая: терраса с видом на горы.", "ko": "아미르 티무르의 고향, 악사라이 유적에서 3분 거리에 산 전망 테라스가 있습니다."}'::jsonb,
   ARRAY['wifi', 'breakfast', 'restaurant', 'terrace', 'tours']::text[],
   ARRAY['https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1677156811762-842312963ecd?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1445019980597-93fa8acb246c?auto=format&fit=crop&w=1600&q=80']::text[], 39.0578, 66.8342),
  ('mikas-qarshi', 'Mikas Qarshi', 'kashkadarya', 'qarshi', 'city', 'Mustaqillik ko''chasi 40, Qarshi', 3, 8.1, 98,
   '{"uz": "Qarshi markazidagi qulay mehmonxona: ish safarlari uchun ish stoli va tezkor Wi-Fi.", "en": "A comfortable hotel in central Qarshi with work desks and fast Wi-Fi for business trips.", "ru": "Удобный отель в центре Карши: рабочие столы и быстрый Wi-Fi для командировок.", "ko": "카르시 중심의 편안한 호텔로 출장객을 위한 업무용 책상과 빠른 와이파이가 있습니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'parking', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[], 38.8606, 65.7891),
  ('mikas-termez', 'Mikas Termiz', 'surkhandarya', 'termez', 'city', 'At-Termiziy ko''chasi 9, Termiz', 4, 8.3, 122,
   '{"uz": "O''zbekistonning eng janubiy shahri: basseyn, buddaviy yodgorliklar va Amudaryo bo''yiga ekskursiyalar.", "en": "Uzbekistan''s southernmost city: a pool, Buddhist sites and trips along the Amu Darya.", "ru": "Самый южный город Узбекистана: бассейн, буддийские памятники и экскурсии вдоль Амударьи.", "ko": "우즈베키스탄 최남단 도시로 수영장, 불교 유적, 아무다리야 강변 투어가 있습니다."}'::jsonb,
   ARRAY['wifi', 'pool', 'restaurant', 'ac', 'tours', 'parking']::text[],
   ARRAY['https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1610641818989-c2051b5e2cfd?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[], 37.2242, 67.2783),
  ('mikas-aydarkul', 'Mikas Aydarkul Yurt Camp', 'navoi', 'aydarkul', 'beach', 'Aydarko''l ko''li qirg''og''i, Nurota tumani', 3, 9.0, 344,
   '{"uz": "Qizilqum cho''li va Aydarko''l orasida: o''tovlarda tunash, ko''l plyaji, tuya safari va gulxan kechasi.", "en": "Between the Kyzylkum desert and Lake Aydarkul: nights in yurts, a lake beach, camel rides and campfires.", "ru": "Между Кызылкумом и озером Айдаркуль: ночь в юртах, пляж на озере, верблюды и костёр.", "ko": "키질쿰 사막과 아이다르쿨 호수 사이에서 유르트 숙박, 호수 해변, 낙타 체험과 캠프파이어를 즐길 수 있습니다."}'::jsonb,
   ARRAY['beach', 'restaurant', 'camel', 'tours', 'parking', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1784714326411-11280b8a9e51?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1774383674588-61ddbda66fbb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1658069226055-2ee8661c5dbe?auto=format&fit=crop&w=1600&q=80']::text[], 40.6233, 66.4361),
  ('mikas-navoi', 'Mikas Navoiy', 'navoi', 'navoi', 'city', 'Islom Karimov ko''chasi 14, Navoiy', 4, 8.2, 87,
   '{"uz": "Navoiy markazida zamonaviy mehmonxona: Nurota va Aydarko''lga sayohatlar shu yerdan boshlanadi.", "en": "A modern hotel in central Navoi, the starting point for trips to Nurata and Lake Aydarkul.", "ru": "Современный отель в центре Навои: отсюда начинаются поездки в Нурату и на Айдаркуль.", "ko": "나보이 중심의 현대식 호텔로 누라타와 아이다르쿨 호수 여행의 출발점입니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'gym', 'parking', 'reception_24']::text[],
   ARRAY['https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80']::text[], 40.0844, 65.3792),
  ('mikas-zaamin', 'Mikas Zomin Mountain', 'jizzakh', 'zaamin', 'nature', 'Zomin milliy bog''i, Jizzax viloyati', 4, 8.8, 276,
   '{"uz": "Zomin milliy bog''idagi archazor orasida: toza havo, sog''lomlashtirish va tog'' yo''llari.", "en": "Among the juniper forests of Zaamin National Park: fresh air, wellness and mountain trails.", "ru": "Среди арчовых лесов Заамина: чистый воздух, оздоровление и горные тропы.", "ko": "자민 국립공원의 향나무 숲속에 있어 맑은 공기와 웰니스, 산길 트레킹을 즐길 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'sauna', 'parking', 'fireplace', 'tours']::text[],
   ARRAY['https://images.unsplash.com/photo-1680789337218-aea1b03ccc41?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1781458378182-0d946f4988cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1550503736-c1a2c9033c03?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1768931707546-f3f59d5b25bd?auto=format&fit=crop&w=1600&q=80']::text[], 39.78, 68.3833),
  ('mikas-gulistan', 'Mikas Guliston', 'syrdarya', 'gulistan', 'city', 'Birlashgan ko''chasi 3, Guliston', 3, 8.0, 64,
   '{"uz": "Toshkent va Samarqand yo''li ustida: qulay tunash, nonushta va bepul avtoturargoh.", "en": "On the road between Tashkent and Samarkand: a comfortable stop with breakfast and free parking.", "ru": "На трассе Ташкент–Самарканд: удобная остановка, завтрак и бесплатная парковка.", "ko": "타슈켄트–사마르칸트 도로변의 편안한 숙소로 조식과 무료 주차를 제공합니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'parking']::text[],
   ARRAY['https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[], 40.4897, 68.7842),
  ('mikas-nukus', 'Mikas Nukus Savitsky', 'karakalpakstan', 'nukus', 'city', 'Savitskiy muzeyi yonida, Nukus', 4, 8.4, 112,
   '{"uz": "Savitskiy muzeyiga 2 daqiqa: Qoraqalpog''iston san''ati va Orolbo''yiga ekspeditsiyalar.", "en": "Two minutes from the Savitsky Museum: Karakalpak art and expeditions to the Aral Sea.", "ru": "2 минуты до музея Савицкого: искусство Каракалпакстана и экспедиции к Аралу.", "ko": "사비츠키 박물관에서 2분, 카라칼파크 예술과 아랄해 탐험을 즐길 수 있습니다."}'::jsonb,
   ARRAY['wifi', 'restaurant', 'tours', 'parking', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80']::text[], 42.46, 59.61),
  ('mikas-moynaq', 'Mikas Aral Camp', 'karakalpakstan', 'moynaq', 'nature', 'Mo''ynoq, kemalar qabristoni yonida', 3, 8.7, 96,
   '{"uz": "Orol dengizining sobiq qirg''og''ida: kemalar qabristoni, cho''l yulduzlari va ekologik turlar.", "en": "On the former shore of the Aral Sea: the ship graveyard, desert stars and eco tours.", "ru": "На бывшем берегу Аральского моря: кладбище кораблей, звёзды пустыни и экотуры.", "ko": "옛 아랄해 연안에서 배의 무덤, 사막의 별, 생태 투어를 경험할 수 있습니다."}'::jsonb,
   ARRAY['restaurant', 'tours', 'breakfast', 'parking']::text[],
   ARRAY['https://images.unsplash.com/photo-1784714326411-11280b8a9e51?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1774383674588-61ddbda66fbb?auto=format&fit=crop&w=1600&q=80']::text[], 43.7703, 59.0214);

-- R7 va R8: kurs davomidagi xonalar (P03 dan beri); testlar va so'rov namunalari ular bilan ishlaydi.
INSERT INTO rooms (number, type, hotel_id, price_per_night, capacity, beds, size_m2, amenities, images) VALUES
  ('R7', 'Standard', 'mikas-tashkent-city', 150, 2, 'double', 26, ARRAY['wifi', 'ac', 'tv', 'minibar', 'safe', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('R8', 'Deluxe', 'mikas-tashkent-city', 210, 2, 'king', 34, ARRAY['wifi', 'ac', 'tv', 'minibar', 'bathtub', 'view']::text[],
   ARRAY['https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1759328257280-28bdb3050be3?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('T101', 'Superior Twin', 'mikas-tashkent-city', 175, 2, 'twin', 30, ARRAY['wifi', 'ac', 'tv', 'desk', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1711059985570-4c32ed12a12c?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('T201', 'Executive Suite', 'mikas-tashkent-city', 340, 3, 'king_sofa', 58, ARRAY['wifi', 'lounge', 'kettle', 'bathtub', 'tv', 'bathrobe']::text[],
   ARRAY['https://images.unsplash.com/photo-1583847268964-b28dc8f51f92?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('T301', 'Presidential Suite', 'mikas-tashkent-city', 890, 4, 'two_king', 120, ARRAY['wifi', 'butler', 'jacuzzi', 'view', 'airport_transfer']::text[],
   ARRAY['https://images.unsplash.com/photo-1583847268964-b28dc8f51f92?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1765547090903-348b711f0eee?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1778205015308-1ed324aea202?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('T401', 'classic', 'mikas-tashkent-chorsu', 125, 2, 'double', 24, ARRAY['wifi', 'ac', 'breakfast', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('T402', 'family', 'mikas-tashkent-chorsu', 190, 4, 'double_twin', 40, ARRAY['wifi', 'ac', 'breakfast', 'kids', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261799672-2469a6c4c6f3?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('A101', 'mountain_view', 'mikas-amirsoy', 230, 2, 'king', 32, ARRAY['wifi', 'view', 'ski_storage', 'kettle', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1781572725438-ac8c41476752?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1551524392-9a61031f0246?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('A102', 'chalet', 'mikas-amirsoy', 420, 5, 'king_sofa', 75, ARRAY['wifi', 'fireplace', 'kitchen', 'ski_storage', 'view']::text[],
   ARRAY['https://images.unsplash.com/photo-1781458378182-0d946f4988cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1614470248543-f3f9a936e5d0?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('A103', 'family', 'mikas-amirsoy', 310, 4, 'double_twin', 48, ARRAY['wifi', 'kids', 'ski_storage', 'tv', 'view']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1737660623119-255f1668f6ec?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('C101', 'mountain_view', 'mikas-chimgan', 160, 2, 'double', 26, ARRAY['wifi', 'view', 'kettle', 'ski_storage']::text[],
   ARRAY['https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1546706442-373624e9c90b?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('C102', 'cottage', 'mikas-chimgan', 290, 5, 'double_twin', 60, ARRAY['wifi', 'fireplace', 'kitchen', 'terrace']::text[],
   ARRAY['https://images.unsplash.com/photo-1781458378182-0d946f4988cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1614470248543-f3f9a936e5d0?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1550503736-c1a2c9033c03?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('V101', 'lake_view', 'mikas-charvak', 190, 2, 'king', 30, ARRAY['wifi', 'view', 'balcony', 'ac']::text[],
   ARRAY['https://images.unsplash.com/photo-1781572725438-ac8c41476752?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1623064696935-0898cae58292?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1759328257280-28bdb3050be3?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('V102', 'bungalow', 'mikas-charvak', 260, 3, 'king_sofa', 42, ARRAY['wifi', 'beach', 'terrace', 'ac', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1584132967334-10e028bd69f7?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1658069226055-2ee8661c5dbe?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('V103', 'cottage', 'mikas-charvak', 380, 6, 'double_twin', 80, ARRAY['wifi', 'kitchen', 'terrace', 'kids', 'beach']::text[],
   ARRAY['https://images.unsplash.com/photo-1782392487710-38efdf25e93c?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1591571045777-2d9123845ef7?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('S101', 'Deluxe', 'mikas-registan', 190, 2, 'double', 32, ARRAY['wifi', 'ac', 'balcony', 'minibar', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1611892440504-42a792e24d32?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261799672-2469a6c4c6f3?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('S102', 'Family', 'mikas-registan', 260, 4, 'double_twin', 44, ARRAY['wifi', 'ac', 'kids', 'tv', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1611892440504-42a792e24d32?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('S201', 'Registan Suite', 'mikas-registan', 420, 3, 'king_sofa', 62, ARRAY['wifi', 'terrace', 'view', 'bathtub', 'kettle', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1727445231749-421ec9a87ffe?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1765547090903-348b711f0eee?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1583847268964-b28dc8f51f92?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('S301', 'standard', 'mikas-samarkand-garden', 135, 2, 'double', 25, ARRAY['wifi', 'ac', 'tv', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1585403842962-4af1e160ee18?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('S302', 'superior_twin', 'mikas-samarkand-garden', 150, 2, 'twin', 28, ARRAY['wifi', 'ac', 'tv', 'desk']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1711059985570-4c32ed12a12c?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('B101', 'Classic', 'mikas-bukhara', 160, 2, 'double', 24, ARRAY['wifi', 'ac', 'breakfast', 'courtyard']::text[],
   ARRAY['https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('B102', 'Courtyard Suite', 'mikas-bukhara', 280, 3, 'king_sofa', 48, ARRAY['wifi', 'courtyard', 'bathtub', 'breakfast', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1765547090903-348b711f0eee?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1744873332014-24b94790f4ac?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1611892440504-42a792e24d32?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('K101', 'Heritage', 'mikas-khiva', 150, 2, 'double', 22, ARRAY['wifi', 'ac', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1744177312163-30c3c053fe53?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('K102', 'Twin', 'mikas-khiva', 165, 2, 'twin', 24, ARRAY['wifi', 'ac', 'terrace', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1711059985570-4c32ed12a12c?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1744177312163-30c3c053fe53?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('U101', 'standard', 'mikas-urgench', 125, 2, 'double', 24, ARRAY['wifi', 'ac', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('U102', 'deluxe', 'mikas-urgench', 170, 3, 'king_sofa', 34, ARRAY['wifi', 'ac', 'tv', 'minibar']::text[],
   ARRAY['https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1759328257280-28bdb3050be3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('N101', 'standard', 'mikas-andijan', 125, 2, 'double', 24, ARRAY['wifi', 'ac', 'tv', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1610641818989-c2051b5e2cfd?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('N102', 'family', 'mikas-andijan', 185, 4, 'double_twin', 38, ARRAY['wifi', 'ac', 'kids', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('G101', 'standard', 'mikas-fergana', 130, 2, 'double', 25, ARRAY['wifi', 'ac', 'tv', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('G102', 'deluxe', 'mikas-fergana', 175, 2, 'king', 32, ARRAY['wifi', 'ac', 'bathtub', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1759328257280-28bdb3050be3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1611892440504-42a792e24d32?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('Q101', 'classic', 'mikas-kokand', 120, 2, 'double', 22, ARRAY['wifi', 'ac', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('M101', 'standard', 'mikas-namangan', 125, 2, 'double', 24, ARRAY['wifi', 'ac', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('M102', 'family', 'mikas-namangan', 180, 4, 'double_twin', 36, ARRAY['wifi', 'ac', 'kids', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1680210851458-b7dc5685e06e?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1551882547-ff40c63fe5fa?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('H101', 'classic', 'mikas-shahrisabz', 130, 2, 'double', 24, ARRAY['wifi', 'ac', 'breakfast', 'view']::text[],
   ARRAY['https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1611892440504-42a792e24d32?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1760261131012-f63e216ecdb9?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('X101', 'standard', 'mikas-qarshi', 120, 2, 'double', 22, ARRAY['wifi', 'ac', 'desk']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1782890790046-2aefb0b503cb?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('E101', 'standard', 'mikas-termez', 130, 2, 'double', 25, ARRAY['wifi', 'ac', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1566073771259-6a8506099945?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('E102', 'deluxe', 'mikas-termez', 175, 3, 'king_sofa', 34, ARRAY['wifi', 'ac', 'minibar', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1578683010236-d716f9a3f461?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1759328257280-28bdb3050be3?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1610641818989-c2051b5e2cfd?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('Y101', 'yurt', 'mikas-aydarkul', 120, 4, 'floor_mattress', 30, ARRAY['breakfast', 'beach', 'camel']::text[],
   ARRAY['https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1774383674588-61ddbda66fbb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1784714326411-11280b8a9e51?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('Y102', 'lake_view', 'mikas-aydarkul', 150, 2, 'double', 22, ARRAY['wifi', 'view', 'breakfast', 'ac']::text[],
   ARRAY['https://images.unsplash.com/photo-1784714326411-11280b8a9e51?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1781572725438-ac8c41476752?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1658069226055-2ee8661c5dbe?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('W101', 'standard', 'mikas-navoi', 120, 2, 'double', 24, ARRAY['wifi', 'ac', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('Z101', 'mountain_view', 'mikas-zaamin', 160, 2, 'king', 28, ARRAY['wifi', 'view', 'kettle']::text[],
   ARRAY['https://images.unsplash.com/photo-1781572725438-ac8c41476752?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1680789337218-aea1b03ccc41?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('Z102', 'cottage', 'mikas-zaamin', 300, 6, 'double_twin', 70, ARRAY['wifi', 'fireplace', 'kitchen', 'terrace']::text[],
   ARRAY['https://images.unsplash.com/photo-1781458378182-0d946f4988cb?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1614470248543-f3f9a936e5d0?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1550503736-c1a2c9033c03?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('L101', 'standard', 'mikas-gulistan', 120, 2, 'double', 22, ARRAY['wifi', 'ac', 'tv']::text[],
   ARRAY['https://images.unsplash.com/photo-1631049307264-da0ec9d70304?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1631049552057-403cdb8f0658?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1630587148265-761cbd139043?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('P101', 'standard', 'mikas-nukus', 125, 2, 'double', 24, ARRAY['wifi', 'ac', 'breakfast']::text[],
   ARRAY['https://images.unsplash.com/photo-1618773928121-c32242e63f39?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1629140727571-9b5c6f6267b4?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1621293954908-907159247fc8?auto=format&fit=crop&w=1600&q=80']::text[]),
  ('O101', 'yurt', 'mikas-moynaq', 125, 4, 'floor_mattress', 30, ARRAY['breakfast', 'tours']::text[],
   ARRAY['https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1784714326411-11280b8a9e51?auto=format&fit=crop&w=1600&q=80', 'https://images.unsplash.com/photo-1774383674588-61ddbda66fbb?auto=format&fit=crop&w=1600&q=80']::text[]);

INSERT INTO restaurants (id, name, region, city, cuisine, price_level, rating, reviews, hotel_id, address, opening_hours, image, latitude, longitude) VALUES
  ('plov-house', 'Mikas Plov House', 'tashkent', 'tashkent', 'uzbek', 2, 9.2, 2140, 'mikas-tashkent-city', 'Amir Temur ko''chasi 15, Toshkent', '11:00–23:00', 'https://images.unsplash.com/photo-1671048116810-6f885b2b35a5?auto=format&fit=crop&w=1600&q=80', 41.3115, 69.279),
  ('sky-lounge', 'Sky Lounge 21', 'tashkent', 'tashkent', 'european', 4, 9.0, 880, 'mikas-tashkent-city', 'Amir Temur ko''chasi 15, 21-qavat', '18:00–02:00', 'https://images.unsplash.com/photo-1653259038915-7cf0b7a4dd6c?auto=format&fit=crop&w=1600&q=80', 41.3112, 69.2799),
  ('seoul-garden', 'Seoul Garden', 'tashkent', 'tashkent', 'korean', 3, 8.9, 1120, NULL, 'Shota Rustaveli ko''chasi 41, Toshkent', '11:00–23:00', 'https://images.unsplash.com/photo-1552960226-639240203497?auto=format&fit=crop&w=1600&q=80', 41.2867, 69.2581),
  ('chorsu-choyxona', 'Chorsu Choyxona', 'tashkent', 'tashkent', 'uzbek', 1, 8.8, 3010, 'mikas-tashkent-chorsu', 'Chorsu bozori yonida', '07:00–22:00', 'https://images.unsplash.com/photo-1602232037779-30b01ac3c457?auto=format&fit=crop&w=1600&q=80', 41.3268, 69.2348),
  ('amirsoy-apres', 'Amirsoy Après-Ski Bar', 'tashkent_region', 'amirsoy', 'european', 3, 9.1, 640, 'mikas-amirsoy', 'Amirsoy kurorti, tushish stansiyasi', '10:00–23:00', 'https://images.unsplash.com/photo-1781461565715-887bd369f481?auto=format&fit=crop&w=1600&q=80', 41.4893, 69.937),
  ('chimgan-view', 'Chimyon Panorama', 'tashkent_region', 'chimgan', 'uzbek', 2, 8.6, 410, 'mikas-chimgan', 'Chimyon, kanat yo''li yonida', '09:00–22:00', 'https://images.unsplash.com/photo-1768931707546-f3f59d5b25bd?auto=format&fit=crop&w=1600&q=80', 41.5368, 70.016),
  ('charvak-fish', 'Charvak Fish & Grill', 'tashkent_region', 'charvak', 'fish', 3, 8.9, 790, 'mikas-charvak', 'Chorvoq suv ombori qirg''og''i', '10:00–24:00', 'https://images.unsplash.com/photo-1584132967334-10e028bd69f7?auto=format&fit=crop&w=1600&q=80', 41.6345, 69.9952),
  ('registan-terrace', 'Registan Terrace', 'samarkand', 'samarkand', 'uzbek', 3, 9.3, 1530, 'mikas-registan', 'Registon ko''chasi 4, Samarqand', '08:00–23:00', 'https://images.unsplash.com/photo-1766832255363-c9f060ade8b0?auto=format&fit=crop&w=1600&q=80', 39.655, 66.9762),
  ('samarkand-wine', 'Samarkand Wine Garden', 'samarkand', 'samarkand', 'european', 3, 8.7, 520, 'mikas-samarkand-garden', 'Universitet xiyoboni 12', '12:00–23:00', 'https://images.unsplash.com/photo-1574966739987-65e38db0f7ce?auto=format&fit=crop&w=1600&q=80', 39.653, 66.957),
  ('bukhara-caravan', 'Bukhara Caravan', 'bukhara', 'bukhara', 'uzbek', 2, 9.0, 1210, 'mikas-bukhara', 'Labi Hovuz, Buxoro', '09:00–23:00', 'https://images.unsplash.com/photo-1608816042754-d69cb2271bea?auto=format&fit=crop&w=1600&q=80', 39.7745, 64.4188),
  ('khiva-teahouse', 'Khiva Tea House', 'khorezm', 'khiva', 'uzbek', 1, 8.8, 690, 'mikas-khiva', 'Ichan Qal''a, Xiva', '08:00–22:00', 'https://images.unsplash.com/photo-1570560258879-af7f8e1447ac?auto=format&fit=crop&w=1600&q=80', 41.378, 60.3645),
  ('urgench-dastarkhan', 'Dastarxon Urganch', 'khorezm', 'urgench', 'uzbek', 2, 8.4, 240, 'mikas-urgench', 'Al-Xorazmiy ko''chasi 25', '10:00–23:00', 'https://images.unsplash.com/photo-1593515463811-63535505f44a?auto=format&fit=crop&w=1600&q=80', 41.5503, 60.634),
  ('andijan-somsa', 'Andijon Somsa Markazi', 'andijan', 'andijan', 'uzbek', 1, 8.7, 980, NULL, 'Bobur shoh ko''chasi 12, Andijon', '07:00–21:00', 'https://images.unsplash.com/photo-1551632436-cbf8dd35adfa?auto=format&fit=crop&w=1600&q=80', 40.783, 72.345),
  ('fergana-garden', 'Farg‘ona Garden Cafe', 'fergana', 'fergana', 'cafe', 2, 8.5, 330, 'mikas-fergana', 'Al-Farg''oniy ko''chasi 8', '08:00–23:00', 'https://images.unsplash.com/photo-1636405189493-181ecf851006?auto=format&fit=crop&w=1600&q=80', 40.3868, 71.787),
  ('namangan-lagmon', 'Namangan Lag‘mon', 'namangan', 'namangan', 'asian', 1, 8.6, 470, NULL, 'Navoiy ko''chasi 18, Namangan', '10:00–22:00', 'https://images.unsplash.com/photo-1631615535272-1106aa1b3854?auto=format&fit=crop&w=1600&q=80', 40.999, 71.673),
  ('shahrisabz-kabob', 'Shahrisabz Kabob', 'kashkadarya', 'shahrisabz', 'steak', 2, 8.5, 210, 'mikas-shahrisabz', 'Oqsaroy yonida', '11:00–23:00', 'https://images.unsplash.com/photo-1712630514718-3830cc6c0d0a?auto=format&fit=crop&w=1600&q=80', 39.0581, 66.834),
  ('aydarkul-campfire', 'Aydarko‘l Campfire Dinner', 'navoi', 'aydarkul', 'uzbek', 2, 9.1, 300, 'mikas-aydarkul', 'Aydarko''l yurt lageri', '19:00–23:00', 'https://images.unsplash.com/photo-1772629691581-77a79ea00eaf?auto=format&fit=crop&w=1600&q=80', 40.624, 66.437),
  ('nukus-aral-fish', 'Aral Fish Nukus', 'karakalpakstan', 'nukus', 'fish', 2, 8.3, 150, 'mikas-nukus', 'Savitskiy muzeyi yonida', '11:00–22:00', 'https://images.unsplash.com/photo-1593515463811-63535505f44a?auto=format&fit=crop&w=1600&q=80', 42.4605, 59.611);

-- P11 Step 2: mijoz egallagan har bir bron urinishi uchun bitta qator.
-- key PRIMARY KEY, shuning uchun u bilan kelgan ikkinchi so'rov qayta bron qilmaydi, shu yerda to'qnashadi.
CREATE TABLE idempotency_keys (
    key            text PRIMARY KEY,
    request_hash   text NOT NULL,
    reservation_id text,                                -- R101, R102 ...: bron yaratilgach to'ldiriladi
    created_at     timestamptz NOT NULL DEFAULT now()
);
-- Kalit 24 soat kerak. Tozalash (rejalashtirilgan ish sifatida):
--   DELETE FROM idempotency_keys WHERE created_at < now() - interval '24 hours';

-- P12 Step 1: the replica's place in the primary's memory. The primary keeps every change the
-- replica has not received yet, so a replica that was stopped for a while can catch up again.
SELECT pg_create_physical_replication_slot('replica');

-- P12b Step 1: ikki fazali commit koordinatorining daftari (lib/api/postgres_commit.dart, tool/commit_cost.dart).
-- "commit" qatori hech qaysi baza tugatishga buyurilmasdan oldin yoziladi. P12c dan beri ilova uni ishlatmaydi (ADR-008).
CREATE TABLE decisions (
    reservation_id text PRIMARY KEY,
    decision       text NOT NULL CHECK (decision IN ('commit', 'abort')),
    decided_at     timestamptz NOT NULL DEFAULT now()
);

-- P12c Step 2: outbox. "Xat qarz" fakti bronning o'z tranzaksiyasida yoziladi. UNIQUE: bir bron uchun bir tasdiq.
CREATE TABLE outbox (
    id             bigint GENERATED ALWAYS AS IDENTITY (START WITH 9001) PRIMARY KEY,
    event          text NOT NULL,
    reservation_id text NOT NULL,
    payload        jsonb NOT NULL,
    sent           boolean NOT NULL DEFAULT false,
    created_at     timestamptz NOT NULL DEFAULT now(),
    UNIQUE (reservation_id, event)
);

-- Email xizmati qaysi xabar id lari uchun xat yuborganini shu yerda yozib qo'yadi. Xabar ikki marta kelishi
-- mumkin, bu jadval xatni ikki marta chiqarmaydi. Qator xabarning har bir takrorini yashab o'tishi kerak.
CREATE TABLE emails (
    note_id        bigint PRIMARY KEY,
    reservation_id text NOT NULL,
    sent_at        timestamptz NOT NULL DEFAULT now()
);

-- P12c Step 3: saga. Bron qaysi qadamda ekani, kartaga ketgan so'rov id lari va mehmonga aytiladigan natija.
CREATE TABLE saga_runs (
    reservation_id text PRIMARY KEY,
    state          text NOT NULL CHECK (state IN
                   ('room_reserved', 'charged', 'done', 'compensating', 'compensated', 'stuck')),
    guest_email    text NOT NULL,
    amount         numeric(10,2) NOT NULL,
    charge_request text NOT NULL,
    refund_request text,
    outcome        text CHECK (outcome IN ('Booked', 'DepositDeclined', 'RoomWithdrawn', 'DepositUnconfirmed')),
    note           text,
    updated_at     timestamptz NOT NULL DEFAULT now()
);

-- P12c Step 5: ikki tahrir bir-birini ko'rmasdan qilingan. Ikkalasi saqlanadi, qabulxona hal qiladi.
CREATE TABLE clashes (
    id             bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    reservation_id text NOT NULL,
    kept_request   text,
    kept_version   jsonb NOT NULL,
    other_request  text,
    other_version  jsonb NOT NULL,
    noticed_at     timestamptz NOT NULL DEFAULT now(),
    UNIQUE NULLS NOT DISTINCT (reservation_id, other_version, other_request)
);
