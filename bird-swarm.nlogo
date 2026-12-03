breed [ birds bird ]

birds-own [
  flockmates       ;; daftar burung terbang lain yang terlihat di dekatnya
  nearest-neighbor ;; burung tetangga paling dekat
  state            ;; status burung: "flying" (terbang) atau "perched" (hinggap di pohon)
  rest-timer       ;; waktu istirahat di pohon sebelum lepas landas lagi
  speed            ;; kecepatan terbang masing-masing burung
]

patches-own [
  is-tree?         ;; apakah kotak ini bagian dari pohon (tempat hinggap)
  is-ground?       ;; apakah kotak ini tanah/rumput
]

globals [
  target-x         ;; posisi X pusat gerak kawanan di langit (agar meliuk-liuk seperti video)
  target-y         ;; posisi Y pusat gerak kawanan di langit
]

;; ==========================================
;; 1. SETUP: MENYIAPKAN DUNIA & BURUNG
;; ==========================================
to setup
  clear-all
  setup-environment
  setup-birds
  set target-x 0
  set target-y 6
  reset-ticks
end

;; Membuat latar langit senja, bukit rumput, dan pepohonan seperti di video
to setup-environment
  ask patches [
    set is-tree? false
    set is-ground? false

    ;; Gradasi langit senja (oranye hangat di bawah, biru keabu-abuan di atas)
    let t (pycor - min-pycor) / (max-pycor - min-pycor)
    let r round (225 - 110 * t)
    let g round (175 - 45 * t)
    let b round (125 + 45 * t)
    set pcolor (list r g b)

    ;; Bukit rumput di bagian bawah
    let hill-height -18 + 2 * sin (pxcor * 4)
    if pycor <= hill-height [
      set is-ground? true
      set pcolor (list (55 + random 12) (88 + random 15) (40 + random 10))
    ]
  ]

  ;; Membuat beberapa pohon/semak di atas bukit tempat burung bisa hinggap
  create-tree -24 -16 4
  create-tree -17 -15 3
  create-tree -3  -17 4
  create-tree 16  -16 4
  create-tree 23  -15 3
end

;; Helper untuk menggambar satu pohon (batang + dedaunan)
to create-tree [ cx cy radius ]
  ;; Batang pohon
  ask patches with [ abs (pxcor - cx) <= 0.6 and pycor >= cy - 3 and pycor <= cy ] [
    set pcolor [70 50 32]
  ]
  ;; Dedaunan tempat burung bertengger
  ask patches with [ distancexy cx (cy + 2) <= radius ] [
    set is-tree? true
    set pcolor (list (38 + random 15) (60 + random 15) (32 + random 10))
  ]
end

;; Membuat kawanan burung di awal simulasi
to setup-birds
  create-birds jumlah-burung [
    set shape "bird"
    set size 1.15
    set color [35 35 42]
    set speed 0.55 + random-float 0.15
    set rest-timer 0

    ;; Sebagian burung mulai terbang berkelompok di langit, sebagian kecil di pohon
    ifelse (boleh-hinggap? and random 100 < 20 and any? patches with [ is-tree? ]) [
      move-to one-of patches with [ is-tree? ]
      set state "perched"
      set rest-timer 40 + random 120
      set heading 0
    ] [
      ;; Muncul bergerombol di langit tengah-kiri seperti awal video
      setxy (-10 + random-float 20) (random-float 16 - 2)
      set heading random-float 360
      set state "flying"
    ]
  ]
end

;; ==========================================
;; 2. GO: LANGKAH SIMULASI SETIAP DETIK (TICK)
;; ==========================================
to go
  ;; Gerakkan titik pusat liukan (murmuration) membentuk pola angka 8 halus di langit
  set target-x 24 * sin (ticks * 1.1)
  set target-y 5 + 9 * sin (ticks * 2.2)

  ask birds [
    ifelse state = "flying" [
      fly
    ] [
      perch
    ]
  ]
  tick
end

;; ==========================================
;; 3. PERILAKU TERBANG (3 ATURAN BOIDS + LIUKAN)
;; ==========================================
to fly
  ;; Cari teman terbang di sekitar dalam jarak pandang
  set flockmates other birds in-radius jarak-pandang with [ state = "flying" ]

  if any? flockmates [
    set nearest-neighbor min-one-of flockmates [ distance myself ]

    ;; ATURAN 1: JAGA JARAK (Separation) - jangan sampai tabrakan!
    ifelse distance nearest-neighbor < jarak-aman [
      separate
    ] [
      ;; ATURAN 2: IKUTI ARAH TEMAN (Alignment)
      align
      ;; ATURAN 3: MENDEKAT KE ROMBONGAN (Cohesion)
      cohere
    ]
  ]

  ;; Efek liukan kawanan (murmuration) seperti awan menari di video
  if mode-murmuration? [
    let dx-t target-x - xcor
    let dy-t target-y - ycor
    if (dx-t != 0 or dy-t != 0) [
      let target-heading atan dx-t dy-t
      turn-at-most (subtract-headings target-heading heading) 3.5
    ]
  ]

  ;; Sedikit gerakan alami agar tidak terlalu kaku seperti robot
  rt (random-float 4 - 2)

  ;; Hindari batas layar dan tanah agar burung tetap terbang di langit
  avoid-edges

  ;; Kesempatan untuk hinggap jika melintas dekat pohon
  if boleh-hinggap? [
    let nearby-tree one-of patches in-radius 1.5 with [ is-tree? ]
    if nearby-tree != nobody and random-float 100 < 3.0 [
      move-to nearby-tree
      set state "perched"
      set rest-timer 80 + random 140
      set color [25 25 30]
      stop
    ]
  ]

  ;; Maju terbang ke depan
  ifelse can-move? speed [
    fd speed
  ] [
    ;; Jika mentok pinggir layar, balik arah ke tengah langit
    let dx-c 0 - xcor
    let dy-c 5 - ycor
    if (dx-c != 0 or dy-c != 0) [
      set heading atan dx-c dy-c
    ]
    if can-move? speed [ fd speed ]
  ]

  ;; Warna burung sedikit lebih gelap saat berkumpul sangat padat (mirip gelombang gelap di video)
  let density count flockmates
  ifelse density > 18 [
    set color [20 20 26]
  ] [
    set color [50 50 58]
  ]
end

;; Aturan 1: Menjauh dari teman yang terlalu dekat
to separate
  ifelse distance nearest-neighbor = 0 [
    rt random-float 360
  ] [
    let away-heading (towards nearest-neighbor + 180) mod 360
    turn-at-most (subtract-headings away-heading heading) belok-pisah
  ]
end

;; Aturan 2: Menyamakan arah terbang dengan rata-rata teman sekitar
to align
  let sum-dx sum [dx] of flockmates
  let sum-dy sum [dy] of flockmates
  if (abs sum-dx > 0.0001 or abs sum-dy > 0.0001) [
    let avg-heading atan sum-dx sum-dy
    turn-at-most (subtract-headings avg-heading heading) belok-searah
  ]
end

;; Aturan 3: Bergerak menuju titik tengah rombongan teman sekitar
to cohere
  let avg-x mean [xcor] of flockmates
  let avg-y mean [ycor] of flockmates
  let dx-c avg-x - xcor
  let dy-c avg-y - ycor
  if (abs dx-c > 0.0001 or abs dy-c > 0.0001) [
    let center-heading atan dx-c dy-c
    turn-at-most (subtract-headings center-heading heading) belok-kumpul
  ]
end

;; Menjaga burung agar tidak keluar layar atau menabrak tanah
to avoid-edges
  let margin-x 6
  let margin-top 5
  let min-sky-y -12

  if xcor < min-pxcor + margin-x [
    turn-at-most (subtract-headings 90 heading) 12
  ]
  if xcor > max-pxcor - margin-x [
    turn-at-most (subtract-headings 270 heading) 12
  ]
  if ycor > max-pycor - margin-top [
    turn-at-most (subtract-headings 180 heading) 12
  ]
  if ycor < min-sky-y [
    turn-at-most (subtract-headings 0 heading) 14
  ]
end

;; Membatasi sudut belok agar burung berbelok halus (tidak patah-patah)
to turn-at-most [ turn max-turn ]
  ifelse abs turn > max-turn [
    ifelse turn > 0 [
      rt max-turn
    ] [
      lt max-turn
    ]
  ] [
    rt turn
  ]
end

;; ==========================================
;; 4. PERILAKU HINGGAP & LEPAS LANDAS MASSAL
;; ==========================================
to perch
  set rest-timer rest-timer - 1

  ;; Jika waktu istirahat habis (atau switch hinggap dimatikan), burung lepas landas!
  if rest-timer <= 0 or not boleh-hinggap? [
    take-off
    ;; Efek menular: burung lain di dekatnya ikut terbang bersama (seperti menit 00:14 di video)
    ask other birds in-radius 5 with [ state = "perched" ] [
      set rest-timer min (list rest-timer (random 12))
    ]
  ]
end

to take-off
  set state "flying"
  set color [35 35 42]
  ;; Terbang miring ke atas menuju langit
  set heading (random-float 90 - 45)
  if can-move? 1.2 [ fd 1.2 ]
end

;; Tombol manual untuk membuat semua burung di pohon langsung terbang serentak
to mass-takeoff
  ask birds with [ state = "perched" ] [
    take-off
  ]
end

;; ==========================================
;; 5. PENGUKUR KEKOMPAKAN (UNTUK GRAFIK)
;; ==========================================
;; 100% = semua burung terbang ke arah yang sama persis
;; 0%   = burung terbang acak ke segala arah
to-report flock-alignment
  let flyers birds with [ state = "flying" ]
  if not any? flyers [ report 0 ]
  let mean-dx mean [dx] of flyers
  let mean-dy mean [dy] of flyers
  report precision (100 * sqrt (mean-dx ^ 2 + mean-dy ^ 2)) 1
end
@#$#@#$#@
GRAPHICS-WINDOW
245
10
905
425
-1
-1
8.0
1
10
1
1
1
0
0
0
1
-40
40
-25
25
1
1
1
ticks
30.0

BUTTON
15
10
120
45
Setup
setup
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
125
10
230
45
Go (Jalan)
go
T
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

BUTTON
15
50
230
83
Lepas Landas Massal!
mass-takeoff
NIL
1
T
OBSERVER
NIL
NIL
NIL
NIL
1

SLIDER
15
95
230
128
jumlah-burung
jumlah-burung
50
600
250.0
10
1
NIL
HORIZONTAL

SLIDER
15
135
230
168
jarak-pandang
jarak-pandang
1
12
5.0
0.5
1
NIL
HORIZONTAL

SLIDER
15
175
230
208
jarak-aman
jarak-aman
0.5
5
1.5
0.25
1
NIL
HORIZONTAL

SLIDER
15
215
230
248
belok-searah
belok-searah
0
20
5.0
0.5
1
NIL
HORIZONTAL

SLIDER
15
255
230
288
belok-kumpul
belok-kumpul
0
20
4.0
0.5
1
NIL
HORIZONTAL

SLIDER
15
295
230
328
belok-pisah
belok-pisah
0
20
6.0
0.5
1
NIL
HORIZONTAL

SWITCH
15
340
230
373
mode-murmuration?
mode-murmuration?
0
1
-1000

SWITCH
15
380
230
413
boleh-hinggap?
boleh-hinggap?
0
1
-1000

MONITOR
245
435
395
480
Burung Terbang
count birds with [ state = "flying" ]
0
1
11

MONITOR
405
435
555
480
Burung Hinggap
count birds with [ state = "perched" ]
0
1
11

MONITOR
245
490
555
535
Tingkat Kekompakan (%)
flock-alignment
1
1
11

PLOT
565
435
905
585
Kekompakan Kawanan (%)
Waktu (ticks)
%
0.0
100.0
0.0
100.0
true
false
"" ""
PENS
"Kompak" 1.0 0 -13345367 true "" "plot flock-alignment"

@#$#@#$#@
## Simulasi Kawanan Burung (Bird Swarm / Murmuration)

Model NetLogo ini mengimplementasikan perilaku kawanan burung (*starling murmuration*) berdasarkan video referensi `1794190369631_Birds-Swarm-Must-See.mp4`.

### Cara Menjalankan
1. Klik **Setup** untuk memunculkan langit senja, bukit, pepohonan, dan kawanan burung.
2. Klik **Go (Jalan)** untuk memulai simulasi.
3. Coba ubah slider di sisi kiri untuk melihat bagaimana perubahan aturan sederhana mengubah pola kawanan!
4. Klik **Lepas Landas Massal!** untuk melihat burung yang hinggap di pohon terbang serentak.

### Aturan Utama (Algoritma Boids)
- **Jaga Jarak (`jarak-aman`, `belok-pisah`)**: Burung menghindar jika terlalu dekat dengan teman agar tidak bertabrakan.
- **Ikuti Arah (`belok-searah`)**: Burung menyamakan arah terbang dengan teman di sekitarnya.
- **Kumpul Bersama (`belok-kumpul`)**: Burung bergerak menuju tengah rombongan agar tidak tertinggal.
- **Mode Murmuration (`mode-murmuration?`)**: Membuat kawanan meliuk-liuk seperti awan di langit senja.
- **Hinggap di Pohon (`boleh-hinggap?`)**: Burung dapat beristirahat di pohon lalu lepas landas secara berantai.
@#$#@#$#@
default
true
0
Polygon -7500403 true true 150 5 40 250 150 205 260 250

bird
true
0
Polygon -7500403 true true 150 30 135 120 20 190 135 170 150 255 165 170 280 190 165 120
@#$#@#$#@
NetLogo 6.4.0
@#$#@#$#@
need-to-manually-make-preview-image
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
@#$#@#$#@
default
0.0
-0.2 0 0.0 1.0
0.0 1 1.0 0.0
0.2 0 0.0 1.0
link direction
true
0
Line -7500403 true 150 150 90 180
Line -7500403 true 150 150 210 180
@#$#@#$#@
0
@#$#@#$#@
