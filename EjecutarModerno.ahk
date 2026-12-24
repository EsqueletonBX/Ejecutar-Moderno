;@Ahk2Exe-SetDescription Ejecutar Moderno
;@Ahk2Exe-SetProductName Ejecutar Moderno
;@Ahk2Exe-SetCompanyName EsqueletonBX
;@Ahk2Exe-SetCopyright © 2026 EsqueletonBX
;@Ahk2Exe-SetFileVersion 1.2.0
;@Ahk2Exe-SetProductVersion 1.2.0
;@Ahk2Exe-SetOrigFilename EjecutarModerno.exe

#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon
#DllLoad gdiplus
#DllLoad dwmapi
; ══════════════════════════════════════════════════════════════════
;  EJECUTAR MODERNO  ·  AutoHotkey v2.0.35
;  Reemplaza al cuadro Ejecutar de Windows (Win+R). Un solo archivo, sin librerías externas.
;  Queda abierto en segundo plano para responder al atajo al instante.
;  Temas: Mica · Mica Alt · Acrílico · Sólido · HyperGlass
;
;  Índice:  Gfx (dibujo) · Tema (colores y materiales) · Papel (vidrio) · Ed (campos) ·
;           Actualiza · Rueda · App
; ══════════════════════════════════════════════════════════════════
KeyHistory(0)
ListLines(0)
Persistent()
App.Start()
Critical("Off")

; ══════════════════════════ DIBUJO (GDI+) ═════════════════════════════
class Gfx {
    static hdc := 0, hbm := 0, viejo := 0, bmp := 0, g := 0, esc := 1
    static pinceles := Map(), lapices := Map(), fuentes := Map(), formatos := Map()
    static fam := Map(), iconos := Map(), letra := "Nítido"
    static x1 := -1e9, y1 := -1e9, x2 := 1e9, y2 := 1e9     ; zona que se está redibujando
    static Fuera(x, y, w, h) => x > this.x2 || y > this.y2 || x + w < this.x1 || y + h < this.y1
    static Zona(z := 0) {
        this.x1 := z ? z[1] : -1e9, this.y1 := z ? z[2] : -1e9, this.x2 := z ? z[1] + z[3] : 1e9, this.y2 := z ? z[2] + z[4] : 1e9
    }

    static Init() {
        si := Buffer(24, 0), NumPut("uint", 1, si)
        DllCall("gdiplus\GdiplusStartup", "ptr*", &t := 0, "ptr", si, "ptr", 0)
        this.fam["n"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h)
        this.fam["s"] := this.Familia(["Segoe UI Semibold"], &h)
        this.fam["l"] := this.Familia(["Segoe UI", "Tahoma", "Arial"], &h2)
        this.fam["m"] := this.Familia(["Cascadia Mono", "Consolas", "DejaVu Sans Mono", "Courier New"], &h2)
        this.negrita := !this.fam["s"]
        if this.negrita
            this.fam["s"] := this.fam["n"]
        SetTimer(ObjBindMethod(this, "Recorta"), -6000)    ; ya arrancó: lo que usó para abrirse se lo devuelve a Windows
    }
    ; Devuelve a Windows la memoria que el programa ya no está usando (la de arrancar, la de una pantalla que
    ; se cerró). No pierde nada: si vuelve a necesitar algo, Windows se lo da al instante
    static Recorta(*) => DllCall("psapi\EmptyWorkingSet", "ptr", -1)
    static Familia(lista, &hay) {
        for n in lista
            if !DllCall("gdiplus\GdipCreateFontFamilyFromName", "wstr", n, "ptr", 0, "ptr*", &f := 0) && f {
                hay := true
                return f
            }
        hay := false
        if (lista.Length > 2)
            DllCall("gdiplus\GdipGetGenericFontFamilySansSerif", "ptr*", &f := 0)
        return lista.Length > 2 ? f : 0
    }
    static Lienzo(pw, ph) {
        if this.g {
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", this.g), DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
            DllCall("SelectObject", "ptr", this.hdc, "ptr", this.viejo), DllCall("DeleteObject", "ptr", this.hbm)
            DllCall("DeleteDC", "ptr", this.hdc)
        }
        bi := Buffer(40, 0)
        NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        this.hdc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        this.hbm := DllCall("CreateDIBSection", "ptr", this.hdc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        this.viejo := DllCall("SelectObject", "ptr", this.hdc, "ptr", this.hbm, "ptr")
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", pw, "int", ph, "int", pw * 4, "int", 0xE200B, "ptr", bits, "ptr*", &b := 0)
        this.bmp := b, this.w := pw, this.h := ph
        this.Contexto(b)
    }
    static Contexto(b) {
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetSmoothingMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", g, "int", this.Suavizado())
        DllCall("gdiplus\GdipScaleWorldTransform", "ptr", g, "float", this.esc, "float", this.esc, "int", 0)
        this.g := g
    }
    ; ¿el botón principal del mouse está apretado ahora mismo? Pregunta al mouse directamente:
    ; GetKeyState contesta según el último aviso leído, y si el de «soltó» se perdió, sigue diciendo que sí
    static BotonAbajo() => DllCall("GetAsyncKeyState", "int", DllCall("GetSystemMetrics", "int", 23) ? 2 : 1, "short") < 0
    static Seccion(pw, ph, &hb, &bits) {                    ; superficie de 32 bits con su propio DC
        bi := Buffer(40, 0), NumPut("uint", 40, "int", pw, "int", -ph, "ushort", 1, "ushort", 32, bi)
        dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr")
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        DllCall("SelectObject", "ptr", dc, "ptr", hb)
        return dc
    }
    ; copia directa de una zona entre el lienzo y otra superficie (guarda = del lienzo hacia afuera)
    static Trae(dc, z, guarda := false) {
        DllCall("gdiplus\GdipFlush", "ptr", this.g, "int", 1), k := this.esc
        x := Max(0, Floor(z[1] * k)), y := Max(0, Floor(z[2] * k)), w := Min(this.w, Ceil((z[1] + z[3]) * k)) - x, h := Min(this.h, Ceil((z[2] + z[4]) * k)) - y
        DllCall("BitBlt", "ptr", guarda ? dc : this.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", guarda ? this.hdc : dc, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("GdiFlush")
    }
    ; 5: ClearType, el más nítido, solo sobre fondo opaco · 3: ajustado a los píxeles · 4: suave
    static Suavizado() => this.letra = "Suave" ? 4 : Tema.opaco ? 5 : 3
    static Limpia(c) => DllCall("gdiplus\GdipGraphicsClear", "ptr", this.g, "uint", c)
    static Pincel(c) {
        if this.pinceles.Has(c)
            return this.pinceles[c]
        if (this.pinceles.Count > 400) {
            for , p in this.pinceles
                DllCall("gdiplus\GdipDeleteBrush", "ptr", p)
            this.pinceles.Clear()
        }
        DllCall("gdiplus\GdipCreateSolidFill", "uint", c, "ptr*", &p := 0)
        return this.pinceles[c] := p
    }
    static Lapiz(c, t) {
        k := c "|" t
        if this.lapices.Has(k)
            return this.lapices[k]
        if (this.lapices.Count > 400) {
            for , p in this.lapices
                DllCall("gdiplus\GdipDeletePen", "ptr", p)
            this.lapices.Clear()
        }
        DllCall("gdiplus\GdipCreatePen1", "uint", c, "float", t, "int", 2, "ptr*", &p := 0)
        DllCall("gdiplus\GdipSetPenLineCap197819", "ptr", p, "int", 2, "int", 2, "int", 0)
        DllCall("gdiplus\GdipSetPenLineJoin", "ptr", p, "int", 2)
        return this.lapices[k] := p
    }
    static Camino(x, y, w, h, r) {
        DllCall("gdiplus\GdipCreatePath", "int", 0, "ptr*", &p := 0)
        if (Tema.redondo && r >= 4 && r <= 7)               ; controles más redondos; el borde de la ventana (8, o 7,4 con el grosor) queda
            r *= 1.75                                       ; igual, para que coincida con la esquina que pone Windows
        r := Min(r, w / 2, h / 2)
        if (r <= 0)
            DllCall("gdiplus\GdipAddPathRectangle", "ptr", p, "float", x, "float", y, "float", w, "float", h)
        else {
            d := r * 2
            for q in [[x, y, 180], [x + w - d, y, 270], [x + w - d, y + h - d, 0], [x, y + h - d, 90]]
                DllCall("gdiplus\GdipAddPathArc", "ptr", p, "float", q[1], "float", q[2], "float", d, "float", d, "float", q[3], "float", 90)
            DllCall("gdiplus\GdipClosePathFigure", "ptr", p)
        }
        return p
    }
    static Caja(x, y, w, h, r, c) {
        if (w <= 0 || h <= 0 || !(c >> 24) || this.Fuera(x, y, w, h))
            return
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", this.Pincel(c), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    static Borde(x, y, w, h, r, c, t := 1) {
        if this.Fuera(x, y, w, h)
            return
        p := this.Camino(x + t / 2, y + t / 2, w - t, h - t, r - t / 2)
        if (Tema.redondo && c = Tema.P.borde && h > 8) {    ; borde de vidrio: más claro arriba, casi nada abajo
            d := Tema.P.oscuro
            DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", this.RectF(x, y - 1, w, h + 2), "uint", d ? 0x4CFFFFFF : 0xE6FFFFFF, "uint", d ? 0x0CFFFFFF : 0x26FFFFFF, "int", 1, "int", 0, "ptr*", &b := 0)
            DllCall("gdiplus\GdipCreatePen2", "ptr", b, "float", t, "int", 2, "ptr*", &pn := 0)
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", pn, "ptr", p)
            DllCall("gdiplus\GdipDeletePen", "ptr", pn), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
        } else
            DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p)
    }
    ; degradado lineal vertical (vert) u horizontal
    static Degrade(x, y, w, h, r, c1, c2, modo := 1) {
        rc := this.RectF(x - 1, y - 1, w + 2, h + 2)
        DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", rc, "uint", c1, "uint", c2, "int", modo, "int", 0, "ptr*", &b := 0)
        p := this.Camino(x, y, w, h, r)
        DllCall("gdiplus\GdipFillPath", "ptr", this.g, "ptr", b, "ptr", p)
        DllCall("gdiplus\GdipDeletePath", "ptr", p), DllCall("gdiplus\GdipDeleteBrush", "ptr", b)
    }
    static RectF(x, y, w, h) {
        b := Buffer(16), NumPut("float", x, "float", y, "float", w, "float", h, b)
        return b
    }
    static Linea(x1, y1, x2, y2, c, t := 1) => DllCall("gdiplus\GdipDrawLine", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", x1, "float", y1, "float", x2, "float", y2)
    static Curva(pts, c, t) {                       ; pts: [x1, y1, x2, y2, ...]
        n := pts.Length // 2
        if (n < 2)
            return
        b := Buffer(n * 8)
        for v in pts
            NumPut("float", v, b, (A_Index - 1) * 4)
        DllCall("gdiplus\GdipDrawLines", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", b, "int", n)
    }
    static Punto(cx, cy, r, c) => DllCall("gdiplus\GdipFillEllipse", "ptr", this.g, "ptr", this.Pincel(c)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    static Aro(cx, cy, r, c, t) => DllCall("gdiplus\GdipDrawEllipse", "ptr", this.g, "ptr", this.Lapiz(c, t)
        , "float", cx - r, "float", cy - r, "float", r * 2, "float", r * 2)
    ; lo que cae fuera del recorte ni se intenta dibujar
    static Recorte(x, y, w, h) => (this.x1 := x, this.y1 := y, this.x2 := x + w, this.y2 := y + h, DllCall("gdiplus\GdipSetClipRect", "ptr", this.g, "float", x, "float", y, "float", w, "float", h, "int", 0))
    static SinRecorte() => (this.Zona(), DllCall("gdiplus\GdipResetClip", "ptr", this.g))

    static Fuente(tam, f) {
        k := tam "|" f
        if this.fuentes.Has(k)
            return this.fuentes[k]
        DllCall("gdiplus\GdipCreateFont", "ptr", this.fam[f], "float", tam, "int", f = "s" && this.negrita ? 1 : 0, "int", 2, "ptr*", &h := 0)
        return this.fuentes[k] := h
    }
    static Formato(al, corta) {
        k := al * 2 + corta
        if this.formatos.Has(k)
            return this.formatos[k]
        DllCall("gdiplus\GdipStringFormatGetGenericTypographic", "ptr*", &g := 0)
        DllCall("gdiplus\GdipCloneStringFormat", "ptr", g, "ptr*", &f := 0)
        DllCall("gdiplus\GdipSetStringFormatFlags", "ptr", f, "int", 0x5804)
        DllCall("gdiplus\GdipSetStringFormatAlign", "ptr", f, "int", al)
        DllCall("gdiplus\GdipSetStringFormatLineAlign", "ptr", f, "int", 1)
        DllCall("gdiplus\GdipSetStringFormatTrimming", "ptr", f, "int", corta ? 3 : 0)
        return this.formatos[k] := f
    }
    ; al: 0 izquierda, 1 centro, 2 derecha.  f: n normal, s seminegrita, l grande, m monoespaciada
    static Texto(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) => this.TextoC(Tr(t), x, y, w, h, tam, c, al, f, corta)
    static TextoC(t, x, y, w, h, tam, c, al := 0, f := "n", corta := false) {
        if (t = "" || this.Fuera(x, y, w, h))
            return
        DllCall("gdiplus\GdipDrawString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(x, y, w, h), "ptr", this.Formato(al, corta), "ptr", this.Pincel(c))
    }
    static Mide(t, tam, f := "n") => this.MideC(Tr(t), tam, f)
    static MideC(t, tam, f := "n") {
        if (t = "")
            return 0
        r := Buffer(16, 0)
        DllCall("gdiplus\GdipMeasureString", "ptr", this.g, "wstr", t, "int", -1, "ptr", this.Fuente(tam, f)
            , "ptr", this.RectF(0, 0, 0, 0), "ptr", this.Formato(0, false), "ptr", r, "ptr", 0, "ptr", 0)
        return NumGet(r, 8, "float")
    }

    ; ── Iconos de línea en una grilla de 24×24 ─────────────────────────
    ; P polilínea · C círculo · D punto · R rectángulo redondeado · A arco
    static dib := Map(
        "ajus", "P 3 7 13 7|P 19 7 21 7|C 16 7 2.6|P 3 17 5 17|P 11 17 21 17|C 8 17 2.6",
        "min", "P 5 12 19 12",
        "maxi", "R 5 5 14 14 2",
        "rest", "R 4 8 12 12 2|P 9 4.5 17.5 4.5 19.5 6.5 19.5 15",
        "cerrar", "P 6 6 18 18|P 18 6 6 18",
        "ok", "P 4 12.5 9.5 18 20 6.5",
        "abajo", "P 7 9.5 12 14.5 17 9.5",
        "combo", "P 8 9 12 5 16 9|P 8 15 12 19 16 15",
        "lupa", "C 10.5 10.5 6.5|P 15.5 15.5 21 21",
        "ejec", "R 3 4.5 18 15 2.5|P 3 8.5 21 8.5|P 8.5 17 14.5 11|P 10 11 14.5 11 14.5 15.5",
        "term", "R 3 4 18 16 2.5|P 7 9.5 10 12 7 14.5|P 12 15 16.5 15",
        "ventana", "R 3 4.5 18 15 2.5|P 3 8.5 21 8.5",
        "reloj", "C 12 12 9|P 12 7 12 12 15.5 14",
        "rayo", "P 13 2.5 5 13.5 11.5 13.5 10.5 21.5 19 10 12.5 10 13 2.5",
        "carpeta", "P 3 6 3 19 21 19 21 8 11.5 8 9.5 5.5 3 5.5 3 7",
        "hoja", "P 6 3 14 3 19 8 19 21 6 21 6 3|P 14 3 14 8 19 8",
        "escudo", "P 12 3 19.5 6 19.5 11.5 12 21 4.5 11.5 4.5 6 12 3",
        "mas", "P 12 5 12 19|P 5 12 19 12",
        "aviso", "C 12 12 9|P 12 7.5 12 13|D 12 16.3 1.1",
        "lapiz", "P 4 20 5 15.5 16 4.5 19.5 8 8.5 19 4 20|P 13.8 6.8 17.2 10.2",
        "borrar", "P 4 6.5 20 6.5|P 9 6.5 9.5 3.8 14.5 3.8 15 6.5|P 6 6.5 7 20.5 17 20.5 18 6.5|P 10 10.5 10.3 16.8|P 14 10.5 13.7 16.8")
    static Icono(n, x, y, tam, c, t := 1.6) {
        if this.Fuera(x, y, tam, tam)
            return
        if !this.iconos.Has(n) {
            r := []
            loop parse this.dib[n], "|"
                r.Push(StrSplit(A_LoopField, " "))
            this.iconos[n] := r
        }
        k := tam / 24
        for q in this.iconos[n]
            switch q[1] {
                case "P":
                    pts := []
                    loop q.Length - 1
                        pts.Push((A_Index & 1 ? x : y) + q[A_Index + 1] * k)
                    this.Curva(pts, c, t)
                case "C": this.Aro(x + q[2] * k, y + q[3] * k, q[4] * k, c, t)
                case "D": this.Punto(x + q[2] * k, y + q[3] * k, q[4] * k, c)
                case "R":
                    p := this.Camino(x + q[2] * k, y + q[3] * k, q[4] * k, q[5] * k, q[6] * k)
                    DllCall("gdiplus\GdipDrawPath", "ptr", this.g, "ptr", this.Lapiz(c, t), "ptr", p)
                    DllCall("gdiplus\GdipDeletePath", "ptr", p)
            }
    }
}

; ══════════════════════════ TEMA Y MATERIALES ═════════════════════════
class Tema {
    static materiales := ["Mica", "Mica Alt", "Acrílico", "Sólido", "HyperGlass"]
    static material := "Acrílico", modo := "Sistema", acento := "Sistema"
    static colores := Map("Celeste", [0x60CDFF, 0x005FB8], "Menta", [0x6CD9B0, 0x0B7A55], "Violeta", [0xC4A7FF, 0x6B3FC4]
        , "Rosa", [0xFF9CC8, 0xB8306F], "Naranja", [0xFFB26B, 0xB0530A], "Rojo", [0xFF99A4, 0xC42B1C], "Amarillo", [0xF9D65C, 0x7A5C00])
    static ordenCol := ["Sistema", "Celeste", "Menta", "Violeta", "Rosa", "Naranja", "Rojo", "Amarillo"]
    static P := {}, opaco := false, falso := false, motor := "Automático", falla := false, intens := "Normal", plano := false, tono := "Predeterminado", tonos := ["Predeterminado", "Grafito"]
    ; HyperGlass: los mismos ajustes que rustyfiles, de 0 a 100
    static vivo := true, escarcha := 52, tinte := 50, refraccion := 67, saturacion := 62, capa := 50, refMax := true, congela := true, vidrioWin := true, redondo := false
    ; los mismos valores de fábrica que rustyfiles
    static vidrioD := Map("escarcha", 52, "tinte", 50, "refraccion", 67, "saturacion", 62, "capa", 50), vidrioL := Map("vivo", 1, "refMax", 1, "congela", 1, "vidrioWin", 1)
    static LeeVidrio(L) {                                   ; L: (clave, valor si no está) => valor guardado
        for k, d in this.vidrioD
            try this.%k% := Max(0, Min(100, Integer(L(k, d))))
        for k, d in this.vidrioL
            this.%k% := L(k, d) = 1
    }
    static GuardaVidrio(d) {                                ; agrega al mapa de config lo del vidrio
        for k in this.vidrioD
            d[k] := this.%k%
        for k in this.vidrioL
            d[k] := this.%k% ? 1 : 0
    }

    static Col(rgb, a) => (Round(a * 255) << 24) | rgb
    static Mezcla(c1, c2, t) {
        r := 0
        for sh in [24, 16, 8, 0]
            a := c1 >> sh & 255, b := c2 >> sh & 255, r |= Round(a + (b - a) * t) << sh
        return r
    }
    static EsOscuro() {
        if (this.modo != "Sistema")
            return this.modo = "Oscuro"
        return !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 0)
    }
    static Acentos() {
        if (this.acento != "Sistema")
            return this.colores[this.acento]
        try {
            h := RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent", "AccentPalette")
            if (StrLen(h) >= 40)
                return [Integer("0x" SubStr(h, 9, 6)), Integer("0x" SubStr(h, 33, 6))]
        }
        return this.colores["Celeste"]
    }
    static Arma() {
        d := this.EsOscuro(), ac := this.Acentos()[d ? 1 : 2]
        C := ObjBindMethod(this, "Col"), t := d ? 0xFFFFFF : 0
        vidrio := this.material = "HyperGlass"
        this.redondo := vidrio && !this.plano               ; HyperGlass: controles más redondos y con borde de vidrio
        lum := (0.299 * (ac >> 16 & 255) + 0.587 * (ac >> 8 & 255) + 0.114 * (ac & 255))
        it := this.intens = "Más transparente" ? 0.55 : this.intens = "Más opaco" ? 1.6 : 1
        cp := this.capa / 100
        ; tonos lisos oscuros: ventana, panel y menús. Los mismos que usa rustyfiles cuando Windows no muestra la transparencia
        liso := this.tono = "Grafito" ? [0xFF202226, 0xFF1A1C1F, 0xFF2A2C2F] : this.plano && this.material = "Acrílico" ? [0xFF2D2D2D, 0xFF222222, 0xFF2F2F2F] : [0xFF202020, 0xFF1B1B1B, 0xFF2C2C2C]
        this.P := {
            oscuro: d,
            fondo: this.plano ? (d ? liso[1] : 0xFFEEF1F5) : C(d ? (this.tono = "Grafito" ? 0x202226 : 0x202020) : 0xF3F3F3, Min(0.95, it * (vidrio ? (this.win ? this.tinte / 100 * 0.4 : (d ? 0.32 : 0.44) * this.capa / 100) : d ? 0.40 : 0.30))),
            panel: this.plano ? (d ? liso[2] : 0xFFFAFBFD) : C(d ? 0x141414 : 0xFFFFFF, Min(0.95, it * (vidrio ? 0.80 * this.capa / 100 : d ? 0.45 : 0.50))),
            hoja: d ? liso[2] : 0xFFFBFCFD,
            tarjeta: d ? liso[3] : 0xFFF9F9F9,
            borde: C(t, d ? 0.08 : 0.09), divisor: C(t, 0.07),
            texto: C(t, d ? 0.97 : 0.92), texto2: C(t, d ? 0.82 : 0.70), texto3: C(t, d ? 0.60 : 0.55),
            sobre: C(t, d ? 0.07 : 0.045), aprieta: C(t, d ? 0.12 : 0.08), sel: C(t, d ? 0.09 : 0.065),
            ; HyperGlass: la capa de superficie decide cuánto tapan el vidrio las tarjetas, los botones y los campos
            num: vidrio && !this.plano ? (d ? C(0x3C3C3C, 0.08 + cp * 0.72) : C(0xFFFFFF, 0.25 + cp * 0.65)) : d ? C(0xFFFFFF, 0.085) : C(0xFFFFFF, 0.78),
            fun: vidrio && !this.plano ? (d ? C(0x2C2C2C, cp * 0.75) : C(0xFFFFFF, 0.10 + cp * 0.70)) : d ? C(0xFFFFFF, 0.042) : C(0xFFFFFF, 0.40),
            campo: vidrio && !this.plano ? (d ? C(0x161616, 0.10 + cp * 0.65) : C(0xFFFFFF, 0.30 + cp * 0.60)) : d ? C(0, 0.24) : C(0xFFFFFF, 0.75),
            acento: C(ac, 1), acento2: C(ac, d ? 0.20 : 0.14), acSel: C(ac, 0.35),
            enAcento: lum > 145 ? C(0, 0.90) : 0xFFFFFFFF, peligro: d ? 0xFFFF99A4 : 0xFFC42B1C
        }
    }
    static Dwm(h, atr, v) {
        try return DllCall("dwmapi\DwmSetWindowAttribute", "ptr", h, "int", atr, "uint*", v, "int", 4, "int")
        return -1
    }
    static win := false, porque := ""
    static UsaWindows() => this.material = "HyperGlass" && this.win
    static SinTransp() => !RegRead("HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "EnableTransparency", 1)
    static Aplica(h) {
        comp := Integer(StrSplit(A_OSVersion, ".")[3]), m := this.material
        ; Igual que RustyFiles: si Windows no muestra transparencias, todos menos HyperGlass usan el mismo tono liso
        this.plano := m = "Sólido" || m != "HyperGlass" && this.motor = "Automático" && (this.falla || this.SinTransp() || comp < (m = "Acrílico" ? 22621 : 22000))
        if (m = "Acrílico" && this.motor = "Automático")   ; igual que en rustyfiles: el acrílico es un gris liso, sin nada atrás
            this.plano := true
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows, con la placa de video. En Windows 11 22H2
        ; o más nuevo, su acrílico; antes, el de Windows 10 si este programa lo tiene. Si no, el vidrio propio
        this.win := m = "HyperGlass" && this.vidrioWin && this.motor = "Automático" && !this.SinTransp() && (comp >= 22621 || comp >= 17134 && this.HasMethod("Compo"))
        this.porque := !this.vidrioWin ? "" : this.win ? (comp >= 22621 ? "Acrílico de Windows 11 (compilación " comp ")" : "Acrílico de Windows 10 (compilación " comp ")")
            : this.SinTransp() ? "Los efectos de transparencia de Windows están apagados: se usa el propio"
            : this.motor != "Automático" ? "El origen del efecto no está en Automático: se usa el propio"
            : "Esta versión de Windows (compilación " comp ") no lo tiene: se usa el propio"
        this.Arma(), d := this.P.oscuro
        this.Dwm(h, 20, d), this.Dwm(h, 33, 2)              ; barra oscura, esquinas redondeadas
        this.Dwm(h, 35, 0xFFFFFFFE)                         ; sin el color de acento de Windows en la franja del título
        this.Dwm(h, 34, m = "HyperGlass" ? 0xFFFFFFFE : 0xFFFFFFFF)     ; HyperGlass: sin el borde fino de Windows, el programa dibuja el suyo
        this.opaco := this.plano
        tipo := m = "Mica" ? 2 : m = "Acrílico" ? 3 : m = "Mica Alt" ? 4 : 1
        entera := false
        ; HyperGlass con el motor de Windows: el desenfoque lo pone Windows (con la placa de video). Si Windows
        ; no muestra transparencias, o es muy viejo, usa el vidrio propio
        this.falso := m != "Sólido" && (this.motor = "Fondo de pantalla" || this.motor = "Automático" && m = "HyperGlass" && !this.win)
        if (this.falso || this.plano)
            tipo := 0, m := ""
        if (this.win && comp >= 22621)                      ; Windows 11: su propio acrílico, detrás de toda la ventana
            this.Dwm(h, 38, 3), entera := true
        else if (tipo > 1 && comp >= 22621)                      ; Windows 11 22H2 o posterior
            this.Dwm(h, 38, tipo), entera := true
        else {
            if (comp >= 22621)
                this.Dwm(h, 38, 1)
            if (comp >= 22000)
                this.Dwm(h, 1029, tipo = 2 || tipo = 4)
            if (comp >= 22000 && (tipo = 2 || tipo = 4))
                entera := true
            else
                this.opaco := !this.falso                   ; Windows sin este material: fondo sólido
        }
        this.entera := entera, this.Margen(h)
        DllCall("SendMessageW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1)     ; activa: si no, Windows pinta el material gris liso
        if (h = App.hwnd)
            Papel.Afinidad(h)
    }
    static entera := false
    static Margen(h) {                                      ; el material de Windows va detrás de toda la ventana
        mg := Buffer(16, 0)
        loop 4
            NumPut("int", this.entera ? -1 : A_Index = 3 ? 1 : 0, mg, (A_Index - 1) * 4)
        try DllCall("dwmapi\DwmExtendFrameIntoClientArea", "ptr", h, "ptr", mg)
    }
}

; ══════════════════════════ FONDO BORROSO PROPIO ══════════════════════
class Papel {
    static bmp := 0, clave := "", mon := [0, 0, 1, 1]
    static Ruta() {
        a := A_AppData "\Microsoft\Windows\Themes\TranscodedWallpaper"
        if FileExist(a)
            return a
        b := Buffer(1040, 0), DllCall("SystemParametersInfoW", "uint", 0x73, "uint", 520, "ptr", b, "uint", 0)
        return StrGet(b)
    }
    static Prepara(h) {                                     ; una copia chica y borrosa del fondo, del tamaño del monitor / 4
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        x := NumGet(mi, 4, "int"), y := NumGet(mi, 8, "int"), w := NumGet(mi, 12, "int") - x, al := NumGet(mi, 16, "int") - y
        k := x "|" y "|" w "|" al "|" Tema.material
        if (k = this.clave)
            return
        if this.bmp
            DllCall("gdiplus\GdipDisposeImage", "ptr", this.bmp)
        this.clave := k, this.mon := [x, y, w, al], im := 0, f := Tema.material = "HyperGlass" ? 14 : Tema.material = "Acrílico" ? 28 : 60
        sw := Max(4, w // f), sh := Max(4, al // f)
        ch := this.Nuevo(sw, sh, &g)
        c := DllCall("GetSysColor", "int", 1, "uint")
        DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", 0xFF000000 | (c & 255) << 16 | c & 0xFF00 | c >> 16 & 255)
        if ((r := this.Ruta()) != "" && FileExist(r) && !DllCall("gdiplus\GdipCreateBitmapFromFile", "wstr", r, "ptr*", &im) && im) {
            DllCall("gdiplus\GdipGetImageWidth", "ptr", im, "uint*", &iw := 0), DllCall("gdiplus\GdipGetImageHeight", "ptr", im, "uint*", &ih := 0)
            e := Max(sw / iw, sh / ih)                      ; ajuste «Rellenar»
            this.Copia(g, im, (sw - iw * e) / 2, (sh - ih * e) / 2, iw * e, ih * e, 0, 0, iw, ih)
            DllCall("gdiplus\GdipDisposeImage", "ptr", im)
        }
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g)
        this.bmp := this.Nuevo(w // 4, al // 4, &g), this.Copia(g, ch, 0, 0, w // 4, al // 4, 0, 0, sw, sh)
        DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", ch)
    }
    static Nuevo(w, h, &g) {
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", b, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        return b
    }
    static Copia(g, im, x, y, w, h, sx, sy, sw, sh) {
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0), DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", im, "float", x, "float", y, "float", w, "float", h
            , "float", sx, "float", sy, "float", sw, "float", sh, "int", 2, "ptr", a, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", a)
    }
    static hdc := 0, hbm := 0, jdc := 0, jbm := 0, jw := 0, jh := 0, lista := ""
    static Monitor(h) {
        mi := Buffer(40, 0), NumPut("uint", 40, mi)
        DllCall("GetMonitorInfoW", "ptr", DllCall("MonitorFromWindow", "ptr", h, "uint", 2, "ptr"), "ptr", mi)
        return NumGet(mi, 4, "int") "|" NumGet(mi, 8, "int") "|" NumGet(mi, 12, "int") "|" NumGet(mi, 16, "int")
    }
    static Completa() {                                     ; el fondo borroso y teñido, a tamaño real
        if this.Vivo() {                                    ; HyperGlass en vivo: lo de atrás se copia de la pantalla
            this.mon := StrSplit(this.Monitor(App.hwnd), "|"), this.mon[3] -= this.mon[1], this.mon[4] -= this.mon[2]
            if this.hdc
                DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
            this.hdc := Gfx.Seccion(this.mon[3], this.mon[4], &hb, &bits), this.hbm := hb, this.hbits := bits
            ; hasta que llegue la primera copia: el tono del tema, no negro
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", this.mon[3], "int", this.mon[4], "int", this.mon[3] * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
            DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
            DllCall("gdiplus\GdipGraphicsClear", "ptr", g, "uint", Tema.P.oscuro ? 0xFF1C1C1C : 0xFFF3F3F3)
            DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
            this.clave := "vivo", this.reg := "", this.kPrev := ""
            return
        }
        this.Prepara(App.hwnd), w := this.mon[3], h := this.mon[4]
        if this.hdc
            DllCall("DeleteDC", "ptr", this.hdc), DllCall("DeleteObject", "ptr", this.hbm)
        this.hdc := Gfx.Seccion(w, h, &hb, &bits), this.hbm := hb, this.hbits := bits
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", w, "int", h, "int", w * 4, "int", 0xE200B, "ptr", bits, "ptr*", &im := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", im, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 3), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        this.Copia(g, this.bmp, 0, 0, w, h, 0, 0, w // 4, h // 4)
        d := Tema.P.oscuro, m := Tema.material
        q := m = "Mica" ? [0x202020, 0.62, 0xF3F3F3, 0.66] : m = "Mica Alt" ? [0x101010, 0.42, 0xDADADA, 0.55] : m = "Acrílico" ? [0x2C2C2C, 0.28, 0xFCFCFC, 0.36] : [0x101010, 0.05, 0xFFFFFF, 0.08]
        DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", Gfx.Pincel(Tema.Col(q[d ? 1 : 3], q[d ? 2 : 4])), "float", 0, "float", 0, "float", w, "float", h)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", im)
    }
    ; px, py: posición en pantalla para la que se arma (si no, la actual)
    static Junta(x, y, w, h, px := "", py := "") {          ; fondo + interfaz de una zona. Devuelve el DC listo para mostrar
        Critical
        if (this.ocupado || this.juntando) && this.jdc      ; se metió en el medio de otra: usa lo que ya está armado
            return this.jdc
        this.juntando := true
        try
            return this.Junta2(x, y, w, h, px, py)
        finally
            this.juntando := false
    }
    static juntando := false
    static Junta2(x, y, w, h, px, py) {
        k := this.Llave(App.hwnd)
        if (k != this.lista || this.clave = "")
            this.Completa(), this.lista := k
        if (this.jw != Gfx.w || this.jh != Gfx.h) {
            if this.jdc
                DllCall("DeleteDC", "ptr", this.jdc), DllCall("DeleteObject", "ptr", this.jbm)
            this.jdc := Gfx.Seccion(Gfx.w, Gfx.h, &hb, &bits), this.jbm := hb, this.jw := Gfx.w, this.jh := Gfx.h
        }
        if (px = "")
            b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", App.hwnd, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Vivo() && !this.moviendo && this.reg != px "|" py "|" Gfx.w "|" Gfx.h "|" this.Ajustes())
            this.Captura(px, py)
        sx := px - this.mon[1] + x, sy := py - this.mon[2] + y
        if (sx < 0 || sy < 0 || sx + w > this.mon[3] || sy + h > this.mon[4])
            DllCall("PatBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x42)
        DllCall("BitBlt", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", this.hdc, "int", sx, "int", sy, "uint", 0xCC0020)
        DllCall("gdi32\GdiAlphaBlend", "ptr", this.jdc, "int", x, "int", y, "int", w, "int", h, "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "uint", 0x01FF0000)
        return this.jdc
    }
    ; ── HyperGlass en vivo: copia lo que hay detrás de la ventana (íconos y otras ventanas) ──
    ; La ventana se excluye de las capturas de pantalla, así la copia muestra lo que tapa.
    static hbits := 0, reg := "", kPrev := "", fVive := 0, fuente := 0
    static cdc := 0, cbm := 0, cw := 0, ch := 0, sdc := 0, sbm := 0, sbits := 0, sAw := 0, sAh := 0, tdc := 0, tbm := 0, prev := Buffer(0), ocupado := false
    static vivoOk := Integer(StrSplit(A_OSVersion, ".")[3]) >= 19041          ; Windows 10 2004 o posterior
    static Llave(h) => this.Monitor(h) "|" Tema.material "|" Tema.P.oscuro "|" (this.Vivo() ? 1 : 0)      ; si cambia, hay que rehacer el fondo
    static Vivo() => this.vivoOk && Tema.vivo && Tema.falso && Tema.material = "HyperGlass"
    ; Para copiar lo de atrás, la ventana se saca de las capturas (afinidad). Solo se hace mientras
    ; el vidrio se está actualizando: si la ventana no está al frente, o justo antes de una captura
    ; de pantalla (Win+Mayús+S o Impr Pant), se vuelve a mostrar con la última imagen del vidrio.
    static afin := false, afinT := 0, pausa := 0, conTeclas := false      ; ojo: «teclas» chocaría con el método Teclas
    static PonAfin(h, on) {
        if (on = this.afin)
            return true
        if this.fuente                                      ; pruebas: no hace falta sacarla de las capturas
            return (this.afin := on, true)
        if !DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", on ? 0x11 : 0) {
            if on
                this.vivoOk := false                        ; este Windows no lo deja: queda el fondo de pantalla
            return false
        }
        this.afin := on, this.afinT := A_TickCount + 150    ; Windows tarda un par de cuadros en aplicarlo
        return true
    }
    static moviendo := false, conMover := false
    static MMover(w, l, m, h) {                             ; 0x231 empieza a arrastrar · 0x232 lo suelta
        if (h != App.hwnd || !this.Vivo())
            return
        Critical
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (m = 0x231) {
            this.moviendo := false
            ; (se probó copiar en cada movimiento: con el procesador no llega a tiempo, quedan copias fantasma y se traba)
            if this.Captura(px, py, true)                   ; todo el monitor de una vez; si no se pudo, sigue copiando en cada movimiento
                this.moviendo := true, this.kPrev := ""
        } else if this.moviendo {
            this.moviendo := false, this.reg := "", this.kPrev := ""
            this.Junta(0, 0, Gfx.w, Gfx.h, px, py)          ; vuelve a copiar solo lo de atrás, con la refracción
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static PuedeCopiar() => this.fuente || this.afin && A_TickCount >= this.afinT
    static Afinidad(h) {
        on := this.Vivo()
        if (on && !this.PonAfin(h, true))
            on := false
        if (!on && !this.fuente)                            ; sin vidrio propio: siempre vuelve a salir en las capturas
            DllCall("SetWindowDisplayAffinity", "ptr", h, "uint", 0), this.afin := false
        if !this.fVive
            this.fVive := ObjBindMethod(this, "Vive")
        SetTimer(this.fVive, on ? 120 : 0), this.clave := "", this.reg := "", this.Teclas(on)
        if (on && !this.conMover)
            OnMessage(0x231, ObjBindMethod(this, "MMover")), OnMessage(0x232, ObjBindMethod(this, "MMover")), this.conMover := true
    }
    static Teclas(on) {                                     ; atajos de captura de pantalla de Windows
        if (on = this.conTeclas)
            return
        for t in ["$#+s", "$PrintScreen", "$#PrintScreen", "$!PrintScreen"]
            try Hotkey(t, ObjBindMethod(this, "Foto", SubStr(t, 2)), on ? "On" : "Off")
        this.conTeclas := on
    }
    static Foto(tecla, *) {                                 ; antes de la captura, la ventana vuelve a aparecer
        this.pausa := A_TickCount + 3000
        if this.afin {
            this.PonAfin(App.hwnd, false)
            loop 2
                try DllCall("dwmapi\DwmFlush")
        }
        SendInput(tecla = "#+s" ? "{Blind}s" : "{Blind}{PrintScreen}")
    }
    static Ajustes() => Tema.escarcha "|" Tema.tinte "|" Tema.refraccion "|" Tema.saturacion "|" Tema.capa "|" Tema.P.oscuro "|" Tema.tono "|" (Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))
    static Vive() {                                         ; cada 120 ms: si cambió lo de atrás, lo vuelve a mostrar
        Critical                                            ; sin esto, un dibujo podía meterse en el medio y cambiar las superficies que se están usando
        h := App.hwnd
        if (!this.Vivo() || !Gfx.g || !DllCall("IsWindowVisible", "ptr", h) || DllCall("IsIconic", "ptr", h))
            return
        if (A_TickCount < this.pausa)                      ; se está sacando una captura de pantalla
            return
        if (Tema.congela && DllCall("GetForegroundWindow", "ptr") != h)
            return this.PonAfin(h, false)                   ; congelado: no copia nada, así que puede salir en las capturas
        if !this.afin
            return this.PonAfin(h, true)                    ; volvió al frente: la saca de las capturas y espera a que se aplique
        if (App.pintando || App.sucio != "" || GetKeyState("LButton", "P") && App.HasOwnProp("arrastre") && App.arrastre)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), px := NumGet(b, 0, "int"), py := NumGet(b, 4, "int")
        if (this.Llave(h) != this.lista || this.clave = "")
            return App.Refresca()
        if !this.Captura(px, py)
            return
        this.Junta(0, 0, Gfx.w, Gfx.h, px, py)
        dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
        DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", this.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", h, "ptr", dc)
    }
    static Suelta(dc, bm) {
        if dc
            DllCall("DeleteDC", "ptr", dc), DllCall("DeleteObject", "ptr", bm)
    }
    ; Copia la zona de la ventana (con margen), la desenfoca, la tiñe y la deja en el fondo.
    ; Devuelve false si lo de atrás no cambió desde la última vez.
    static Captura(px, py, todo := false) {
        Critical
        if this.ocupado                                     ; nunca dos a la vez: la segunda usaría superficies que la primera está cambiando
            return false
        this.ocupado := true
        try
            return this.Captura2(px, py, todo)
        finally
            this.ocupado := false
    }
    ; todo: copia el monitor entero (al empezar a arrastrar), para mover la ventana sin volver a copiar
    static Captura2(px, py, todo := false) {
        if !this.PuedeCopiar()                              ; la ventana todavía sale en la pantalla copiada: se copiaría a sí misma
            return false
        mx := this.mon[1], my := this.mon[2], ww := Gfx.w, wh := Gfx.h, m := 64
        x0 := Max(mx, px - m), y0 := Max(my, py - m), x1 := Min(mx + this.mon[3], px + ww + m), y1 := Min(my + this.mon[4], py + wh + m)
        if todo
            x0 := mx, y0 := my, x1 := mx + this.mon[3], y1 := my + this.mon[4]
        rw := x1 - x0, rh := y1 - y0
        if (rw <= 0 || rh <= 0)
            return false
        if (rw > this.cw || rh > this.ch)
            this.Suelta(this.cdc, this.cbm), this.cw := Max(rw, this.cw), this.ch := Max(rh, this.ch), this.cdc := Gfx.Seccion(this.cw, this.ch, &hb, &bits), this.cbm := hb
        pan := this.fuente || DllCall("GetDC", "ptr", 0, "ptr")              ; fuente: solo para las pruebas
        DllCall("BitBlt", "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "ptr", pan, "int", x0, "int", y0, "uint", 0x40CC0020)
        if !this.fuente
            DllCall("ReleaseDC", "ptr", 0, "ptr", pan)
        ; se trabaja a la mitad del tamaño: alcanza para el desenfoque y es cuatro veces más rápido
        sw := Max(2, Ceil(rw / 2)), sh := Max(2, Ceil(rh / 2))
        if (sw > this.sAw || sh > this.sAh) {                ; solo cambia si la zona crece, nunca al mover la escarcha
            aw := Max(sw, Ceil(this.cw / 2) + 2), ah := Max(sh, Ceil(this.ch / 2) + 2)
            this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := 0
            this.sdc := Gfx.Seccion(aw, ah, &hb, &bits), this.sbm := hb, this.sbits := bits
            this.tdc := Gfx.Seccion(aw, ah, &hb2, &bits2), this.tbm := hb2
            if (!bits || !bits2) {
                this.Suelta(this.sdc, this.sbm), this.Suelta(this.tdc, this.tbm), this.sdc := this.tdc := this.sAw := this.sAh := 0
                return false
            }
            this.sAw := aw, this.sAh := ah, this.prev := Buffer(aw * ah * 4, 0)
        }
        DllCall("SetStretchBltMode", "ptr", this.sdc, "int", 4), DllCall("SetBrushOrgEx", "ptr", this.sdc, "int", 0, "int", 0, "ptr", 0)
        DllCall("StretchBlt", "ptr", this.sdc, "int", 0, "int", 0, "int", sw, "int", sh, "ptr", this.cdc, "int", 0, "int", 0, "int", rw, "int", rh, "uint", 0xCC0020)
        DllCall("GdiFlush")
        aj := this.Ajustes(), k := x0 "|" y0 "|" rw "|" rh "|" px "|" py "|" ww "|" wh "|" aj, n := this.sAw * 4 * sh
        if (!todo && k == this.kPrev && DllCall("ntdll\RtlCompareMemory", "ptr", this.sbits, "ptr", this.prev, "uptr", n, "uptr") = n)
            return (this.reg := px "|" py "|" ww "|" wh "|" aj, false)
        DllCall("RtlMoveMemory", "ptr", this.prev, "ptr", this.sbits, "uptr", n), this.kPrev := k
        this.Desenfoca(sw, sh, Round(Tema.escarcha / 100 * 24))
        ; agranda lo chico sobre el fondo, con saturación y tinte
        mw := this.mon[3], mh := this.mon[4]
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", mw, "int", mh, "int", mw * 4, "int", 0xE200B, "ptr", this.hbits, "ptr*", &dst := 0)
        DllCall("gdiplus\GdipGetImageGraphicsContext", "ptr", dst, "ptr*", &g := 0)
        DllCall("gdiplus\GdipSetInterpolationMode", "ptr", g, "int", 7), DllCall("gdiplus\GdipSetPixelOffsetMode", "ptr", g, "int", 4)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
        DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", sw, "int", sh, "int", this.sAw * 4, "int", 0x22009, "ptr", this.sbits, "ptr*", &src := 0)
        at := this.Matriz()
        dx := x0 - mx, dy := y0 - my
        DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", dx, "float", dy, "float", rw, "float", rh
            , "float", 0, "float", 0, "float", sw, "float", sh, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
        DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
        d := Tema.P.oscuro, sx := rw / sw, sy := rh / sh     ; píxeles de pantalla por píxel chico
        ; refracción: en los bordes se ve lo que hay un poco más afuera, como a través de un vidrio grueso
        if (!todo && Tema.refraccion > 0 && !(Tema.refMax && DllCall("IsZoomed", "ptr", App.hwnd))) {
            b := Round((5 + Tema.refraccion / 100 * 17) * Gfx.esc), e := 1 + Tema.refraccion / 100 * 2.5, wx := px - x0, wy := py - y0
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 1)
            for q in [[wx, wy, b, wh, wx - b * (e - 1), wy, b * e, wh], [wx + ww - b, wy, b, wh, wx + ww - b, wy, b * e, wh]
                , [wx, wy, ww, b, wx, wy - b * (e - 1), ww, b * e], [wx, wy + wh - b, ww, b, wx, wy + wh - b, ww, b * e]]
                DllCall("gdiplus\GdipDrawImageRectRect", "ptr", g, "ptr", src, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4]
                    , "float", q[5] / sx, "float", q[6] / sy, "float", q[7] / sx, "float", q[8] / sy, "int", 2, "ptr", at, "ptr", 0, "ptr", 0)
            DllCall("gdiplus\GdipSetCompositingMode", "ptr", g, "int", 0)
            a := Round(Tema.refraccion / 100 * (d ? 70 : 110)) << 24 | 0xFFFFFF
            for q in [[wx, wy, b, wh, 0, a, 0], [wx + ww - b, wy, b, wh, 0, 0, a], [wx, wy, ww, b, 1, a, 0], [wx, wy + wh - b, ww, b, 1, 0, a]] {
                DllCall("gdiplus\GdipCreateLineBrushFromRect", "ptr", Gfx.RectF(q[1] + dx - 1, q[2] + dy - 1, q[3] + 2, q[4] + 2), "uint", q[6], "uint", q[7], "int", q[5], "int", 0, "ptr*", &br := 0)
                DllCall("gdiplus\GdipFillRectangle", "ptr", g, "ptr", br, "float", q[1] + dx, "float", q[2] + dy, "float", q[3], "float", q[4])
                DllCall("gdiplus\GdipDeleteBrush", "ptr", br)
            }
        }
        DllCall("gdiplus\GdipDisposeImageAttributes", "ptr", at), DllCall("gdiplus\GdipDisposeImage", "ptr", src)
        DllCall("gdiplus\GdipFlush", "ptr", g, "int", 1), DllCall("gdiplus\GdipDeleteGraphics", "ptr", g), DllCall("gdiplus\GdipDisposeImage", "ptr", dst)
        DllCall("GdiFlush")
        this.reg := px "|" py "|" ww "|" wh "|" aj
        return true
    }
    ; Desenfoque parejo con GDI puro (anda igual en cualquier equipo): cada pasada promedia
    ; la imagen con una copia corrida 1, 2, 4, 8… píxeles, para un lado y para el otro.
    ; Juntas dan una campana suave, sin cuadraditos.
    static Desenfoca(w, h, r) {
        a := this.sdc, c := this.tdc, s := 1
        while (s <= r && s < w && s < h) {
            for q in [[0, 0, s, 0], [s, 0, 0, 0], [0, 0, 0, s], [0, s, 0, 0]] {      ; derecha, izquierda, abajo, arriba
                hz := A_Index <= 2
                DllCall("BitBlt", "ptr", c, "int", 0, "int", 0, "int", w, "int", h, "ptr", a, "int", 0, "int", 0, "uint", 0xCC0020)
                DllCall("gdi32\GdiAlphaBlend", "ptr", a, "int", q[1], "int", q[2], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s)
                    , "ptr", c, "int", q[3], "int", q[4], "int", w - (hz ? s : 0), "int", h - (hz ? 0 : s), "uint", 0x800000)
            }
            s *= 2
        }
        DllCall("GdiFlush")
    }
    ; saturación y tinte en una sola matriz de color: sale = k · (saturado) + (1 − k) · tono
    static Matriz() {
        s := Tema.saturacion / 100 * 2, d := Tema.P.oscuro
        k := 1 - Tema.tinte / 100 * (d ? 0.85 : 0.9)
        tn := d ? (Tema.tono = "Grafito" ? 0x202226 : 0x1C1C1C) : 0xF3F3F3
        T := [(tn >> 16 & 255) / 255, (tn >> 8 & 255) / 255, (tn & 255) / 255], L := [0.2126, 0.7152, 0.0722]
        m := Buffer(100, 0)
        loop 3 {
            i := A_Index
            loop 3
                NumPut("float", k * ((1 - s) * L[i] + (A_Index = i ? s : 0)), m, ((i - 1) * 5 + A_Index - 1) * 4)
        }
        loop 3
            NumPut("float", (1 - k) * T[A_Index], m, (20 + A_Index - 1) * 4)
        NumPut("float", 1, m, 23 * 4)                       ; opaco siempre
        DllCall("gdiplus\GdipCreateImageAttributes", "ptr*", &a := 0)
        DllCall("gdiplus\GdipSetImageAttributesWrapMode", "ptr", a, "int", 3, "uint", 0, "int", 0)
        DllCall("gdiplus\GdipSetImageAttributesColorMatrix", "ptr", a, "int", 0, "int", 1, "ptr", m, "ptr", 0, "int", 0)
        return a
    }

}

; ══════════════════════════ CAMPOS CHICOS ═════════════════════════════
class Ed {
    __New(t := "", calc := false) {
        this.t := t, this.c := StrLen(t), this.a := this.c, this.calc := calc
        this.des := 0, this.ox := 0, this.tam := 15, this.f := "n", this.undo := []
    }
    Pon(t) {
        this.Guarda()
        this.t := t, this.c := this.a := StrLen(t)
    }
    Guarda() {
        if (!this.undo.Length || this.undo[-1] !== this.t)
            this.undo.Push(this.t)
        if (this.undo.Length > 60)
            this.undo.RemoveAt(1)
    }
    Deshace() {
        while this.undo.Length {
            t := this.undo.Pop()
            if (t !== this.t) {
                this.t := t, this.c := this.a := StrLen(t)
                return
            }
        }
    }
    Sel => SubStr(this.t, Min(this.a, this.c) + 1, Abs(this.a - this.c))
    Izq => SubStr(this.t, 1, this.c)
    Quita() {
        if (this.a = this.c)
            return false
        i := Min(this.a, this.c), f := Max(this.a, this.c)
        this.t := SubStr(this.t, 1, i) SubStr(this.t, f + 1), this.c := this.a := i
        return true
    }
    Mete(s) {
        this.Guarda(), this.Quita()
        this.t := SubStr(this.t, 1, this.c) s SubStr(this.t, this.c + 1)
        this.c += StrLen(s), this.a := this.c
    }
    Pieza() => this.c > 1 && (NumGet(StrPtr(this.t), (this.c - 2) * 2, "ushort") & 0xFC00) = 0xD800 ? 2 : this.c > 0 ? 1 : 0
    Atras() {
        this.Guarda()
        if !this.Quita() {
            n := this.Pieza()
            this.t := SubStr(this.t, 1, this.c - n) SubStr(this.t, this.c + 1), this.c -= n, this.a := this.c
        }
    }
    Supr() {
        this.Guarda()
        if !this.Quita()
            this.t := SubStr(this.t, 1, this.c) SubStr(this.t, this.c + 2)
    }
    Mueve(p, may) {
        p := Max(0, Min(StrLen(this.t), p)), d := p > this.c ? 1 : -1       ; sin quedar en medio de un emoji
        this.c := p && p < StrLen(this.t) && (NumGet(StrPtr(this.t), p * 2, "ushort") & 0xFC00) = 0xDC00 ? p + d : p
        if !may
            this.a := this.c
    }
    PosDe(x) {                                              ; índice del texto bajo el mouse
        x -= this.ox, prev := 0
        loop StrLen(this.t) {
            w := Gfx.MideC(SubStr(this.t, 1, A_Index), this.tam, this.f)
            if (x < (prev + w) / 2)
                return A_Index - 1
            prev := w
        }
        return StrLen(this.t)
    }
    Dibuja(x, y, w, h, tam, f, col, der, foco) {
        P := Tema.P
        this.tam := tam, this.f := f
        tot := Gfx.MideC(this.t, tam, f), xc := Gfx.MideC(this.Izq, tam, f)
        if (tot <= w - 2)
            ox := der ? x + w - tot - 2 : x
        else {
            this.des := Max(xc - w + 4, Min(this.des, xc))
            this.des := Max(0, Min(this.des, tot - w + 4)), ox := x - this.des
        }
        this.ox := ox
        App.Clip(x - 1, y, w + 2, h)
        if (foco && this.a != this.c) {
            xa := Gfx.MideC(SubStr(this.t, 1, this.a), tam, f)
            Gfx.Caja(ox + Min(xa, xc), y + h / 2 - tam * 0.7, Abs(xa - xc), tam * 1.4, 3, P.acSel)
        }
        Gfx.TextoC(this.t, ox, y, tot + 20, h, tam, col, 0, f)
        if (foco && App.parpadeo && this.a = this.c)
            Gfx.Linea(ox + xc + 0.5, y + h / 2 - tam * 0.62, ox + xc + 0.5, y + h / 2 + tam * 0.62, P.acento, 1.5)
        App.ClipFin()
    }
}

; ══════════════════════════ ACTUALIZACIONES ═══════════════════════════
; Cada tanto (se elige en Ajustes) mira en GitHub cuál es el último release del programa. Solo avisa: instalar lo decide cada uno.
class Actualiza {
    static web := "https://esqueletonbxapp.netlify.app/", api := "https://api.github.com/repos/", gh := "https://github.com/", via := 1, clave := "", cada := "abrir", est := "", nueva := "", nov := "", arch := "", falla := "", cuando := "", h := 0, t0 := 0, manual := false
    static cadas := ["abrir", "hora", "dia", "semana", "nunca"], cadaT := ["Cada vez que lo abro", "Cada hora", "Una vez por día", "Una vez por semana", "Nunca"]
    static Repo => "EsqueletonBX/" RegExReplace(this.clave, "Modern[oa]$", "-$0")       ; Calculadora-Moderna, Bloc-Moderno, Grabadora-Moderna
    static Cfg => App.dir "\config.ini"
    static Temp => A_Temp "\" this.clave "-Instalador.exe"
    static Ini(clave, buscar := true) {
        this.clave := clave, this.cada := IniRead(this.Cfg, "actualizaciones", "cada", IniRead(this.Cfg, "actualizaciones", "sola", 1) = 0 ? "nunca" : "abrir"), this.cuando := IniRead(this.Cfg, "actualizaciones", "cuando", "")
        this.fMira := ObjBindMethod(this, "Mira"), v := IniRead(this.Cfg, "actualizaciones", "version", "")
        try FileDelete(this.Temp)                           ; el instalador de la actualización anterior
        if (v != App.version)
            this.Anota("version", App.version), v != "" && VerCompare(App.version, v) > 0 ? App.Aviso("Listo: se actualizó a la versión " App.version) : 0
        if !this.Cual
            this.cada := "abrir"
        if buscar
            SetTimer(ObjBindMethod(this, "Turno", true), -1200), SetTimer(ObjBindMethod(this, "Turno"), 3600000)
    }
    static Anota(k, v) {
        try DirCreate(App.dir), IniWrite(v, this.Cfg, "actualizaciones", k)
    }
    static Cual {                                           ; lugar de la opción elegida en la lista
        get {
            for k in this.cadas
                if (k = this.cada)
                    return A_Index
            return 0
        }
    }
    static Turno(abre := false) {                           ; ¿ya toca buscar?
        m := 99999
        if (this.cuando != "")                              ; vacía, AutoHotkey la toma como «ahora»
            try m := DateDiff(A_Now, this.cuando, "Minutes")
        if (abre && (p := IniRead(this.Cfg, "actualizaciones", "pendiente", "")) != "" && VerCompare(p, App.version) > 0)
            m := 99999                                      ; ya se había encontrado una y quedó sin instalar
        cada := Map("abrir", abre ? 0 : 1200, "hora", 55, "dia", 1200, "semana", 9900)
        if (this.cada != "nunca" && (m >= cada[this.cada] || m < 0) && !this.h)
            this.Busca()
    }
    static AlVolver() {                                     ; ya estaba abierto y se trajo adelante: cuenta como abrirlo
        if (this.cada = "abrir" && this.clave != "" && !this.h && (!this.t0 || A_TickCount - this.t0 >= 600000))
            this.Busca()                                    ; como mucho cada 10 minutos, para que GitHub no lo corte
    }
    static PonCada(i) => (this.cada := this.cadas[i], this.Anota("cada", this.cada), App.Refresca(), this.Turno())
    static DetCada => this.cada = "nunca" ? "Está apagado: podés buscarlas con el botón de arriba" : "Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"
    static Pide(via) {                                      ; 1: datos del release · 2: la página del último release, por si GitHub limita lo primero
        this.via := via
        try {
            this.h := ComObject("WinHttp.WinHttpRequest.5.1"), this.h.SetTimeouts(15000, 15000, 15000, 60000)
            this.h.Open("GET", via = 1 ? this.api this.Repo "/releases/latest" : this.gh this.Repo "/releases/latest", true)
            this.h.SetRequestHeader("User-Agent", this.clave "/" App.version), this.h.SetRequestHeader("Cache-Control", "no-cache")
            if (via = 1)
                this.h.SetRequestHeader("Accept", "application/vnd.github+json")
            this.h.Send(), this.t0 := A_TickCount, SetTimer(this.fMira, 200)
        } catch
            this.Mal("No se pudo conectar. Revisá internet")
        App.Refresca()
    }
    static Busca(manual := false, *) {
        if this.h
            return
        this.manual := manual, this.est := "busca", this.falla := "", this.Pide(1)
    }
    static Mal(t) {
        SetTimer(this.fMira, 0), this.h := 0, this.falla := t, this.est := this.nueva != "" ? "hay" : this.manual ? "falla" : "", App.Refresca()
        if (t != "" && this.manual && App.vista != "ajus")
            App.Aviso(t)
    }
    static Mira() {                                         ; espera sin trabar la ventana
        s := 0, t := ""
        try {
            this.h.WaitForResponse(0)
            try s := this.h.Status
        } catch
            return this.Mal("No se pudo conectar. Revisá internet")
        if (s = 200)
            try b := this.h.ResponseBody, t := Trim(StrGet(NumGet(ComObjValue(b), 8 + A_PtrSize, "ptr"), b.MaxIndex() + 1, "UTF-8"), " `t`r`n")
        if (!s || this.via = 1 && s = 200 && !(SubStr(t, -1) = "}" && InStr(t, '"body"'))) {      ; todavía no llegó, o llegó una parte
            if (A_TickCount - this.t0 > 25000)
                this.Mal(s ? "GitHub no trajo los datos esperados" : "Tardó demasiado. Probá de nuevo más tarde")
            return
        }
        SetTimer(this.fMira, 0), dir := ""
        try dir := this.h.Option[1]                         ; la dirección a la que llevó «latest» termina en el número de versión
        this.h := 0
        if (this.via = 1 && s = 200)
            return this.Lee(t)
        if (this.via = 1 && s != 404)
            return this.Pide(2)
        if (s = 200 && (RegExMatch(dir, "/releases/tag/([^/?#]*?(\d+(?:\.\d+)+))$", &v) || RegExMatch(t, "/\Q" this.Repo "\E/releases/tag/([^/?#`"&<> ]*?(\d+(?:\.\d+)+))[`"&]", &v)))
            return this.Compara(v[2], "", this.gh this.Repo "/releases/download/" v[1] "/" this.clave "-Instalador.exe")
        this.Mal(s = 404 || s = 200 ? "Todavía no hay versiones publicadas" : "GitHub no respondió bien (" s "). Probá más tarde")
    }
    static Lee(t) {
        if !RegExMatch(t, '"tag_name"\s*:\s*"[^"]*?(\d+(?:\.\d+)+)"', &v)
            return this.Mal("GitHub no trajo los datos esperados")
        u := RegExMatch(t, '"browser_download_url"\s*:\s*"([^"\\]+/' this.clave '-Instalador\.exe)"', &a) && InStr(a[1], this.gh this.Repo "/") = 1 ? a[1] : ""
        this.Compara(v[1], RegExMatch(t, '"body"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &n) ? this.Renglon(n[1]) : "", u)
    }
    static Renglon(s) {                                     ; el primer renglón del texto del release, sin las marcas de formato
        for q in StrSplit(StrReplace(StrReplace(s, "\\", Chr(1)), "\r", "\n"), "\n") {
            while RegExMatch(q, "\\u([0-9a-fA-F]{4})", &u)
                q := StrReplace(q, u[0], Chr(Integer("0x" u[1])))
            q := StrReplace(StrReplace(StrReplace(q, '\"', '"'), "\/", "/"), Chr(1), "\")
            q := Trim(RegExReplace(RegExReplace(Trim(q), "^(?:#+|[-*•])\s+"), "\*\*|``"))
            if (q != "")
                return StrLen(q) > 100 ? RTrim(SubStr(q, 1, 99)) "…" : q
        }
        return ""
    }
    static Compara(v, nov, u) {
        this.cuando := A_Now, this.Anota("cuando", A_Now)
        if (u = "" || VerCompare(v, App.version) <= 0) {    ; sin instalador adjunto, todavía no está lista
            this.nueva := "", this.est := "dia", App.Refresca()
            return
        }
        this.Anota("pendiente", v), otra := this.nueva != v, this.nueva := v, this.nov := nov, this.arch := u, this.est := "hay", App.Refresca()
        if (!this.manual && otra)
            App.Aviso("Hay una versión nueva, la " v ". Tocá el botón de arriba para actualizar")
    }
    static Puesta => A_IsCompiled && InStr(A_ScriptFullPath, EnvGet("LOCALAPPDATA") "\Programs\") = 1
    static Instala(*) {
        if !this.Puesta {                                   ; se usa sin instalar: la baja de la página
            try Run(this.web)
            return
        }
        if (this.h || !App.PuedeCerrar())
            return
        this.manual := true, this.falla := "", this.est := "baja", this.h := 1, App.Refresca()
        SetTimer(() => this.Baja(), -50)                    ; primero que se vea «Descargando…»
    }
    static Baja() {
        try FileDelete(this.Temp)
        try Download("*0 " this.arch, this.Temp)      ; la ventana sigue respondiendo mientras baja
        catch
            return this.Mal("No se pudo descargar. Revisá internet")
        this.h := 0
        if !this.Sana(this.Temp) {
            try FileDelete(this.Temp)
            return this.Mal("La descarga llegó incompleta. Probá de nuevo más tarde")
        }
        if !App.PuedeCerrar()                               ; empezó a usarlo mientras bajaba
            return this.Mal("")
        try Run('"' this.Temp '" /silencioso /abrir')
        catch
            return this.Mal("Windows no dejó abrir el instalador")
        App.CierraYa()
    }
    static Sana(f) {                                        ; ¿es el instalador de esa versión, y está entero?
        try {
            b := FileRead(f, "RAW"), p := NumGet(b, 60, "uint"), n := NumGet(b, p + 6, "ushort"), s := p + 24 + NumGet(b, p + 20, "ushort"), fin := 0
            if (NumGet(b, 0, "ushort") != 0x5A4D || NumGet(b, p, "uint") != 0x4550)
                return false
            loop n
                fin := Max(fin, NumGet(b, s + (A_Index - 1) * 40 + 16, "uint") + NumGet(b, s + (A_Index - 1) * 40 + 20, "uint"))
            return b.Size >= fin && VerCompare(FileGetVersion(f), this.nueva ".0") = 0
        }
        return false
    }
    ; ── En la página de Ajustes ────────────────────────────────────────
    static Titulo => this.est = "hay" || this.est = "baja" ? "Versión " this.nueva " disponible" : this.est = "dia" ? "Tenés la última versión" : "Versión " App.version
    static Detalle {
        get {
            if (this.falla != "")
                return this.falla
            if (this.est = "hay")
                return this.nov != "" ? this.nov : "Tarda unos segundos y se vuelve a abrir sola"
            if (this.est = "baja")
                return "Cuando termine, se cierra y se vuelve a abrir ya actualizado"
            return this.cuando = "" ? "Todavía no se buscaron actualizaciones" : "Última búsqueda: " FormatTime(this.cuando, "dd/MM/yyyy HH:mm")
        }
    }
    ; botón arriba de la ventana, mientras haya una versión nueva. xd: borde derecho. Devuelve lo que ocupa
    static Arriba(xd, y, corto := false) {
        if (this.nueva = "" || App.vista = "ajus")
            return 0
        P := Tema.P, id := "act.p", oc := this.est = "baja", t := oc ? "Descargando…" : corto ? "Actualizar" : "Actualizar a la " this.nueva
        w := Ceil(Gfx.Mide(t, 13, "s")) + 24, x := xd - w
        App.Fondo(id, x, y, w, 26, 6, oc ? P.num : P.acento), Gfx.Texto(t, x, y - 1, w, 26, 13, oc ? P.texto3 : P.enAcento, 1, "s", true)
        App.Hit(id, x, y, w, 26, oc ? 0 : () => SetTimer(() => this.Instala(), -1))
        return w + 10
    }
    static Boton(x, y, w) {
        P := Tema.P, id := "act.b", hay := this.est = "hay", oc := this.h != 0
        t := this.est = "busca" ? "Buscando…" : this.est = "baja" ? "Descargando…" : hay ? "Actualizar ahora" : "Buscar actualizaciones"
        App.Fondo(id, x, y, w, 36, 6, hay ? P.acento : P.num), Gfx.Borde(x, y, w, 36, 6, P.borde), Gfx.Texto(t, x, y - 1, w, 36, 13.5, hay ? P.enAcento : oc ? P.texto3 : P.texto, 1, hay ? "s" : "n", true)
        App.Hit(id, x, y, w, 36, oc ? 0 : hay ? () => SetTimer(() => this.Instala(), -1) : () => this.Busca(true))
    }
}
; ══════════════════════════ DESPLAZAMIENTO SUAVE ══════════════════════
class Rueda {
    static meta := Map(), pos := Map(), puesto := Map(), anda := false, fn := 0, propio := false
    static tira := 0, fPre := 0                             ; tira: toda la página de Ajustes ya dibujada, a lo largo
    static Gira(k, d) {                                     ; k: lista o página · d: cuánto se mueve
        mx := App.lim[k].max, a := App.scr.Get(k, 0)
        if !App.animV {
            App.scr[k] := Max(0, Min(mx, a + d))
            if !this.Muestra(k)
                App.Refresca()
            return
        }
        if !this.meta.Has(k)
            App.scr[k] := a := Round(a * Gfx.esc) / Gfx.esc, this.meta[k] := a, this.pos[k] := a, this.puesto[k] := a
        this.meta[k] := Max(0, Min(mx, this.meta[k] + d))
        if this.anda
            return
        if !this.fn
            this.fn := ObjBindMethod(this, "Corre")
        this.anda := true, SetTimer(this.fn, -1)
    }
    static Ms() {
        static f := (DllCall("QueryPerformanceFrequency", "int64*", &q := 0), q)
        DllCall("QueryPerformanceCounter", "int64*", &t := 0)
        return t / f * 1000
    }
    static Corre() {                                        ; un paso por cada cuadro de la pantalla, hasta llegar
        Critical("Off")
        t := this.Ms() - 12, listo := true
        try while this.meta.Count {
            ah := this.Ms()
            if (App.sucio = "" || ah - t > 200)
                listo := this.Paso(Min(50, ah - t)), t := ah
            if listo
                try DllCall("dwmapi\DwmFlush")
            if (this.Ms() - ah < 4)                         ; sin composición de Windows no espera: se espera acá
                DllCall("Sleep", "uint", 7)
            Sleep(-1)                                       ; atiende la rueda, el mouse y el dibujo
        }
        this.meta.Clear(), this.anda := false, this.propio := true, App.Refresca(), this.propio := false
        if !this.fLibera
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)                       ; cinco segundos sin deslizar: se tira la tira
    }
    static Paso(dt) {                                       ; devuelve si ya quedó en pantalla
        Critical
        cual := ""
        for k in this.meta.Clone() {
            if (!App.lim.Has(k) || App.scr.Get(k, 0) != this.puesto[k]) {      ; cambió de página, o se movió la barra con el mouse
                this.meta.Delete(k)
                continue
            }
            f := this.meta[k] - this.pos[k], mn := 1 / Gfx.esc, s := Max(mn, Abs(f) * (1 - Exp(-dt / 60)))      ; nunca menos de un píxel: así no se arrastra al llegar
            this.pos[k] := Abs(f) <= s ? this.meta[k] : this.pos[k] + (f > 0 ? s : -s)
            App.scr[k] := this.puesto[k] := Round(this.pos[k] * Gfx.esc) / Gfx.esc       ; en píxeles enteros, para que el texto no tiemble
            if (this.pos[k] = this.meta[k])
                this.meta.Delete(k)
            cual := k
        }
        r := cual = "" || this.meta.Count < 2 && this.Muestra(cual)
        if !r
            this.propio := true, App.Refresca(), this.propio := false
        Critical("Off")
        return r
    }
    ; ── Ajustes: la página se dibuja entera una vez, y al moverla solo se copia el pedazo que se ve ──
    static Vence() {                                        ; algo cambió: la próxima vez se vuelve a dibujar
        if this.propio
            return
        if (this.tira && App.vista != "ajus")
            this.Suelta(), SetTimer(ObjBindMethod(Gfx, "Recorta"), -1000)
        if this.tira
            this.tira.ok := false
        if (App.vista = "ajus" && this.tira) {              ; solo si se está usando: entrar a Ajustes no la arma
            if !this.fPre
                this.fPre := ObjBindMethod(this, "Antes")
            SetTimer(this.fPre, -150)
        }
    }
    ; la tira ocupa varios MB: si no se desliza por un rato, se tira y se devuelve la memoria
    static fLibera := 0
    static Libera() {
        if (this.anda || App.arrastre || !this.tira)
            return
        this.Suelta(), Gfx.Recorta()
    }
    static Antes() {                                        ; la prepara apenas hay un momento libre
        if (App.vista != "ajus" || App.arrastre)
            return
        if (App.sucio != "" || App.pintando)
            SetTimer(this.fPre, -150)
        else if this.Puede("ajus")
            this.Prepara()
    }
    static Puede(k) => k = "ajus" && App.vista = "ajus" && !App.pintando && !App.pop && !(App.HasOwnProp("dlg") && App.dlg) && App.avisoT = ""
        && Tema.material != "HyperGlass" && Gfx.g && App.escUsada = Gfx.esc && App.lim.Has(k) && App.lim[k].max > 0
    static Suelta() {
        if (t := this.tira)
            this.tira := 0, DllCall("gdiplus\GdipDeleteGraphics", "ptr", t.g), DllCall("gdiplus\GdipDisposeImage", "ptr", t.bmp), DllCall("SelectObject", "ptr", t.hdc, "ptr", t.viejo), DllCall("DeleteObject", "ptr", t.hbm), DllCall("DeleteDC", "ptr", t.hdc)
    }
    static Prepara() {
        Critical
        L := App.lim["ajus"], e := Gfx.esc, w := Gfx.w, alto := Gfx.h + Ceil(L.max * e) + 1
        if ((t := this.tira) && t.ok && t.w = w && t.esc = e && t.y = L.y && t.max = L.max && t.x = L.x)
            return true
        if (w * alto > 30000000 || App.pintando)
            return false
        P := ["g", "hdc", "hbm", "viejo", "bmp", "w", "h"], g0 := {}, t := this.tira
        for n in P
            g0.%n% := Gfx.%n%
        if (t && (t.w != w || t.h != alto || t.esc != e))
            this.Suelta(), t := 0
        l0 := App.lim, s0 := App.scr["ajus"], so := App.sobre, an := App.anim, sg := App.sigue, h0 := App.hitsN, c0 := App.clips, z0 := App.HasOwnProp("zona") ? App.zona : 0, l1 := App.lim.Clone(), ap := App.HasOwnProp("pildora") ? [App.altoPrev, App.pildora] : 0
        l1["ajus"] := {x: L.x, y: L.y, w: L.w, h: L.h, max: 0}
        App.pintando := true                                ; un dibujo que llegue mientras tanto espera su turno
        try {
            if t {
                for n in P
                    Gfx.%n% := t.%n%
            } else
                Gfx.g := 0, Gfx.Lienzo(w, alto)
            App.lim := l1, App.scr["ajus"] := 0, App.sobre := "", App.anim := Map()
            App.Pinta(w / e, alto / e, [L.x, L.y, L.w, alto / e - L.y])
            DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
            t := {ok: true, esc: e, x: L.x, y: L.y, max: L.max}
            for n in P
                t.%n% := Gfx.%n%
            this.tira := t
        } finally {
            for n in P
                Gfx.%n% := g0.%n%
            App.lim := l0, App.scr["ajus"] := s0, App.sobre := so, App.anim := an, App.sigue := sg, App.hitsN := h0, App.clips := c0, App.zona := z0, App.pintando := false
            if ap
                App.altoPrev := ap[1], App.pildora := ap[2]
            if App.repinta                                  ; llegó un pedido de dibujo mientras tanto
                App.repinta := false, this.propio := true, App.Refresca(), this.propio := false
        }
        return true
    }
    static Muestra(k) {                                     ; copia a la ventana el pedazo que corresponde
        if (!this.Puede(k) || App.sucio != "" || !this.Prepara())
            return false
        Critical
        t := this.tira, L := App.lim[k], e := Gfx.esc, sc := Round(App.scr[k] * e)
        x := Ceil((L.x + 12) * e), y := Round(L.y * e), w := Round((L.x + L.w) * e) - x, h := Round((L.y + L.h) * e) - y
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("BitBlt", "ptr", Gfx.hdc, "int", x, "int", y, "int", w, "int", h, "ptr", t.hdc, "int", x, "int", y + sc, "uint", 0xCC0020)
        DllCall("GdiFlush")
        al := Max(24, L.h * L.h / (L.h + L.max)), an := App.presion = "barra." k || App.sobre = "barra." k ? 6 : 3
        Gfx.Caja(L.x + L.w - 4 - an, L.y + 3 + (L.h - 6 - al) * App.scr[k] / L.max, an, al, an / 2, Tema.P.texto3)
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1), DllCall("GdiFlush")
        this.Botones(L, App.scr[k])
        dc := DllCall("GetDC", "ptr", App.hwnd, "ptr"), de := Tema.falso ? Papel.Junta(x, y, w, h) : Gfx.hdc
        DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", w, "int", h, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
        DllCall("ReleaseDC", "ptr", App.hwnd, "ptr", dc)
        if !this.fLibera                                    ; también al arrastrar la barra: si después no se usa, se tira
            this.fLibera := ObjBindMethod(this, "Libera")
        SetTimer(this.fLibera, -5000)
        return true
    }
    static Botones(L, s) {                                  ; los botones se corren junto con el dibujo
        d := s - (L.HasOwnProp("va") ? L.va : L.s0), L.va := s
        if !d
            return
        q := []
        for z in App.hits {
            if (z.x >= L.x + 18 && z.x + z.w <= L.x + L.w - 14 && z.y >= L.y && z.y < L.y + L.h) {
                b := Min(L.y + L.h, z.y + z.h - d), z.y := Max(L.y, z.y - d), z.h := b - z.y
                if (z.h <= 0) {
                    App.rects.Delete(z.id)
                    continue
                }
                App.rects[z.id] := [z.x, z.y, z.w, z.h]
            }
            q.Push(z)
        }
        App.hits := q
    }
}
; ══════════════════════════ IDIOMA DE LA INTERFAZ ════════════════════════
; Los textos se escriben en español en todo el programa y se traducen al dibujarlos.
; Lo que escribe la persona (documentos, nombres de archivo, búsquedas) nunca pasa por acá.
class Lengua {
    static lang := "es", en := Map(), pat := [], falta := 0
    static nombres := ["Español", "English"], codigos := ["es", "en"]
    static Sistema() {                                      ; español si Windows está en español; si no, inglés
        id := 0
        try id := DllCall("GetUserDefaultUILanguage", "ushort")
        return (id & 0x3FF) = 0x0A ? "es" : "en"
    }
    static Pon(c) {
        this.lang := c = "en" ? "en" : "es", this.ya.Clear()
        if (this.lang = "en" && !this.en.Count)            ; la lista se carga recién cuando hace falta
            LenguaEn.Carga()
    }
    static ya := Map()                                      ; lo que ya se tradujo con un patrón, o que no tiene traducción
    static Tr(s) {
        if (this.lang = "es" || !(s is String) || s = "")
            return s
        if this.en.Has(s)
            return this.en[s]
        if this.ya.Has(s)
            return this.ya[s]
        r := s
        if RegExMatch(s, "[A-Za-zÁÉÍÓÚáéíóúñÑ]")             ; los números solos no se traducen
            for p in this.pat                               ; textos armados con datos: «Lín 3, Col 5», «¿Reemplazar «nota.txt»?»
                if RegExMatch(s, p[1], &m) {
                    r := p[2] is String ? RegExReplace(s, p[1], p[2]) : p[2](m)
                    break
                }
        if (r == s && this.falta && RegExMatch(s, "[a-zA-ZáéíóúñÁÉÍÓÚÑ]{3}"))   ; solo para las pruebas: anota lo que falta traducir
            this.falta[s] := 1
        if (this.ya.Count > 3000)
            this.ya.Clear()
        return this.ya[s] := r
    }
    static Lineas(s) {                                      ; un texto de varios renglones: cada uno por separado
        if (this.lang = "es" || !InStr(s, "`n"))
            return this.Tr(s)
        r := ""
        loop parse s, "`n"
            r .= (A_Index = 1 ? "" : "`n") this.Tr(A_LoopField)
        return r
    }
}
Tr(s) => Lengua.Tr(s)

; ══════════════════════════ TRADUCCIONES AL INGLÉS ════════════════════════
; Se genera con act/hace_en.py a partir de act/en_comun.py y en.py: no editar a mano.
class LenguaEn {
    static Carga() {
        m := Lengua.en, p := Lengua.pat
        m["Sistema"] := "System"
        m["Oscuro"] := "Dark"
        m["Claro"] := "Light"
        m["Acrílico"] := "Acrylic"
        m["Sólido"] := "Solid"
        m["Predeterminado"] := "Default"
        m["Grafito"] := "Graphite"
        m["Más transparente"] := "More transparent"
        m["Más opaco"] := "More opaque"
        m["Nítido"] := "Sharp"
        m["Suave"] := "Smooth"
        m["Automático"] := "Automatic"
        m["Fondo de pantalla"] := "Wallpaper"
        m["Celeste"] := "Sky blue"
        m["Menta"] := "Mint"
        m["Violeta"] := "Violet"
        m["Rosa"] := "Pink"
        m["Naranja"] := "Orange"
        m["Rojo"] := "Red"
        m["Amarillo"] := "Yellow"
        m["Sistema (el de Windows)"] := "System (the Windows one)"
        m["Ajustes"] := "Settings"
        m["Actualizaciones"] := "Updates"
        m["Apariencia"] := "Appearance"
        m["Idioma"] := "Language"
        m["Idioma de los menús y botones"] := "Language of menus and buttons"
        m["Buscar actualizaciones automáticamente"] := "Check for updates automatically"
        m["Material de la ventana"] := "Window material"
        m["Origen del efecto"] := "Effect source"
        m["Todos los materiales, menos Sólido, muestran tu fondo desenfocado"] := "All materials except Solid show your blurred wallpaper"
        m["Automático elige lo mejor para cada material"] := "Automatic chooses the best for each material"
        m["Tono liso, sin transparencia"] := "Plain color, no transparency"
        m["Tono liso: tu Windows no está mostrando la transparencia"] := "Plain color: your Windows is not showing transparency"
        m["Dibujado por el programa con tu fondo de pantalla"] := "Drawn by the app using your wallpaper"
        m["Dibujado por Windows"] := "Drawn by Windows"
        m["Color de fondo"] := "Background color"
        m["El de cada material, o el gris azulado del tema graphite de rustyfiles"] := "Each material's own, or the bluish gray of rustyfiles' graphite theme"
        m["Se nota en el tema oscuro y con el fondo liso"] := "Noticeable in the dark theme with a plain background"
        m["Transparencia"] := "Transparency"
        m["Con este material no cambia nada: el fondo es liso"] := "With this material it changes nothing: the background is plain"
        m["Cuánto se ve lo que hay detrás"] := "How much of what is behind shows through"
        m["Tema"] := "Theme"
        m["Oscuro, claro o el que use Windows"] := "Dark, light or whatever Windows uses"
        m["Color de acento"] := "Accent color"
        m["Tamaño de la interfaz"] := "Interface size"
        m["Agranda o achica menús y botones"] := "Makes menus and buttons bigger or smaller"
        m["Letra de los menús"] := "Menu font"
        m["Nítido usa el ClearType de Windows cuando el fondo es liso"] := "Sharp uses Windows ClearType when the background is plain"
        m["Animaciones"] := "Animations"
        m["Al minimizar, maximizar y pasar el mouse"] := "When minimizing, maximizing and hovering"
        m["Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo."] := "Made by EsqueletonBX with AutoHotkey 2.0.35. You don't need to install AutoHotkey to use it."
        m["Abrir Configuración"] := "Open Settings"
        m["No se pudo abrir Configuración"] := "Couldn't open Settings"
        m["Te lleva a Configuración. Windows pide que lo elijas vos"] := "Takes you to Windows Settings. Windows asks you to choose it yourself"
        m["Siempre visible"] := "Always on top"
        m["Siempre visible: activado"] := "Always on top: on"
        m["Siempre visible: desactivado"] := "Always on top: off"
        m["Aceptar"] := "OK"
        m["Cancelar"] := "Cancel"
        m["Cerrar"] := "Close"
        m["Guardar"] := "Save"
        m["Minimizar"] := "Minimize"
        m["Maximizar"] := "Maximize"
        m["Restaurar"] := "Restore"
        m["Primero respondé la pregunta que está abierta"] := "First answer the open question"
        m["Cada vez que lo abro"] := "Every time I open it"
        m["Cada hora"] := "Every hour"
        m["Una vez por día"] := "Once a day"
        m["Una vez por semana"] := "Once a week"
        m["Nunca"] := "Never"
        m["Está apagado: podés buscarlas con el botón de arriba"] := "It's off: you can check with the button above"
        m["Sin enviar datos tuyos. Solo avisa: vos elegís cuándo instalar"] := "Sends none of your data. It only lets you know: you choose when to install"
        m["No se pudo conectar. Revisá internet"] := "Couldn't connect. Check your internet"
        m["GitHub no trajo los datos esperados"] := "GitHub didn't return the expected data"
        m["Tardó demasiado. Probá de nuevo más tarde"] := "It took too long. Try again later"
        m["Todavía no hay versiones publicadas"] := "No versions published yet"
        m["No se pudo descargar. Revisá internet"] := "Couldn't download. Check your internet"
        m["La descarga llegó incompleta. Probá de nuevo más tarde"] := "The download was incomplete. Try again later"
        m["Windows no dejó abrir el instalador"] := "Windows didn't allow opening the installer"
        m["Tenés la última versión"] := "You have the latest version"
        m["Tarda unos segundos y se vuelve a abrir sola"] := "It takes a few seconds and reopens by itself"
        m["Cuando termine, se cierra y se vuelve a abrir ya actualizado"] := "When it's done, it closes and reopens already updated"
        m["Todavía no se buscaron actualizaciones"] := "Updates haven't been checked yet"
        m["Descargando…"] := "Downloading…"
        m["Actualizar"] := "Update"
        m["Buscando…"] := "Checking…"
        m["Actualizar ahora"] := "Update now"
        m["Buscar actualizaciones"] := "Check for updates"
        m["Vidrio en vivo: se ve lo que hay detrás de la ventana"] := "Live glass: shows what is behind the window"
        m["Ver lo que hay detrás"] := "Show what is behind"
        m["Tu Windows no lo permite: se ve el fondo de pantalla"] := "Your Windows doesn't allow it: the wallpaper is shown"
        m["En vivo: íconos y ventanas de atrás"] := "Live: icons and windows behind"
        m["Solo el fondo de pantalla. La ventana sale en las capturas"] := "Only the wallpaper. The window appears in screenshots"
        m["Escarcha"] := "Frost"
        m["Cuánto se desenfoca lo que hay detrás"] := "How much what is behind is blurred"
        m["Tinte"] := "Tint"
        m["Oscurece o aclara el vidrio para que se lea bien"] := "Darkens or lightens the glass so text is easy to read"
        m["Refracción de bordes"] := "Edge refraction"
        m["Los bordes curvan lo de atrás, como un vidrio grueso"] := "The edges bend what is behind, like thick glass"
        m["Saturación de color"] := "Color saturation"
        m["Colores más apagados o más vivos"] := "Duller or more vivid colors"
        m["Capa de superficie"] := "Surface layer"
        m["Un velo claro y parejo por encima del vidrio"] := "An even, light veil over the glass"
        m["Sin refracción si está maximizada"] := "No refraction when maximized"
        m["Desactiva la refracción de bordes en las ventanas maximizadas"] := "Turns off edge refraction on maximized windows"
        m["Congelar el vidrio cuando no esté al frente"] := "Freeze the glass when not in front"
        m["Se actualiza solo mientras la ventana está adelante. Gasta menos"] := "Updates only while the window is in front. Uses less power"
        m["Configuración de HyperGlass"] := "HyperGlass settings"
        m["Los cambios se ven al instante"] := "Changes show instantly"
        m["Restablecer valores"] := "Reset to defaults"
        m["Cuánto se desenfoca. En 0 es transparente"] := "How much it blurs. At 0 it is clear"
        m["Cuánto tono del tema va encima del vidrio"] := "How much theme tone goes over the glass"
        m["Cuánto desvían los bordes lo de atrás"] := "How much the edges bend what is behind"
        m["Qué tan intensos se ven los colores"] := "How intense the colors look"
        m["Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"] := "How much the surfaces cover the glass. Too low is hard to read"
        m["Guarda la última imagen y gasta menos"] := "Keeps the last image and uses less power"
        m["Actualizar el vidrio al arrastrar"] := "Update the glass while dragging"
        m["Copia lo de atrás en cada movimiento. Puede quedar atrasado"] := "Copies what is behind on every move. It may lag behind"
        m["Mientras arrastrás, el fondo queda quieto y se actualiza al soltar"] := "While dragging, the background stays still and updates on release"
        m["Motor del vidrio"] := "Glass engine"
        m["Propio"] := "Own"
        m["Windows: fluido al arrastrar, con menos ajustes"] := "Windows: smooth when dragging, fewer settings"
        m["Windows no muestra transparencias: se usa el propio"] := "Windows isn't showing transparency: the app's own glass is used"
        m["Propio: todos los ajustes, quieto al arrastrar"] := "Own: all settings, still while dragging"
        m["Los efectos de transparencia de Windows están apagados: se usa el propio"] := "Windows transparency effects are off: the app's own glass is used"
        m["El origen del efecto no está en Automático: se usa el propio"] := "The effect source isn't Automatic: the app's own glass is used"
        m["Gris acrílico liso, igual que en rustyfiles"] := "Plain acrylic gray, same as rustyfiles"
        m["Ejecutar"] := "Run"
        m["No buscar"] := "Don't search"
        m["Abrir Ejecutar"] := "Open Run"
        m["Salir"] := "Exit"
        m["Se canceló: no se dieron los permisos de administrador"] := "Canceled: administrator permission was not given"
        m["Examinar"] := "Browse"
        m["Programas y documentos (*.exe`; *.lnk`; *.bat`; *.cmd`; *.msc`; *.txt`; *.pdf)"] := "Programs and documents (*.exe`; *.lnk`; *.bat`; *.cmd`; *.msc`; *.txt`; *.pdf)"
        m["Símbolo del sistema"] := "Command Prompt"
        m["Terminal de Windows"] := "Windows Terminal"
        m["Panel de control"] := "Control Panel"
        m["Configuración"] := "Settings"
        m["Administrador de tareas"] := "Task Manager"
        m["Editor del Registro"] := "Registry Editor"
        m["Configuración del sistema"] := "System Configuration"
        m["Programas y características"] := "Programs and Features"
        m["Conexiones de red"] := "Network Connections"
        m["Propiedades del sistema"] := "System Properties"
        m["Administrador de dispositivos"] := "Device Manager"
        m["Administración de discos"] := "Disk Management"
        m["Servicios"] := "Services"
        m["Visor de eventos"] := "Event Viewer"
        m["Administración de equipos"] := "Computer Management"
        m["Programador de tareas"] := "Task Scheduler"
        m["Directivas de grupo"] := "Group Policy"
        m["Usuarios y grupos locales"] := "Local Users and Groups"
        m["Cuentas de usuario"] := "User Accounts"
        m["Sonido"] := "Sound"
        m["Pantalla"] := "Display"
        m["Fecha y hora"] := "Date and Time"
        m["Opciones de energía"] := "Power Options"
        m["Firewall de Windows"] := "Windows Firewall"
        m["Opciones de Internet"] := "Internet Options"
        m["Región"] := "Region"
        m["Controles de juego"] := "Game Controllers"
        m["Mezclador de volumen"] := "Volume Mixer"
        m["Monitor de recursos"] := "Resource Monitor"
        m["Monitor de rendimiento"] := "Performance Monitor"
        m["Características de Windows"] := "Windows Features"
        m["Restaurar sistema"] := "System Restore"
        m["Diagnóstico de memoria"] := "Memory Diagnostic"
        m["Diagnóstico de DirectX"] := "DirectX Diagnostic Tool"
        m["Información del sistema"] := "System Information"
        m["Liberador de espacio en disco"] := "Disk Cleanup"
        m["Optimizar unidades"] := "Optimize Drives"
        m["Escritorio remoto"] := "Remote Desktop"
        m["Teclado en pantalla"] := "On-Screen Keyboard"
        m["Lupa"] := "Magnifier"
        m["Mapa de caracteres"] := "Character Map"
        m["Bloc de notas"] := "Notepad"
        m["Calculadora"] := "Calculator"
        m["Explorador de archivos"] := "File Explorer"
        m["Recortes"] := "Snipping Tool"
        m["Archivos temporales"] := "Temporary files"
        m["Datos de programas (Roaming)"] := "App data (Roaming)"
        m["Datos de programas (Local)"] := "App data (Local)"
        m["Programas que arrancan con Windows"] := "Programs that start with Windows"
        m["Todas las aplicaciones"] := "All apps"
        m["Menú Enviar a"] := "Send to menu"
        m["Archivos recientes"] := "Recent files"
        m["Descargas"] := "Downloads"
        m["Tu carpeta de usuario"] := "Your user folder"
        m["Reiniciar ahora"] := "Restart now"
        m["Recientes"] := "Recent"
        m["Para empezar"] := "To get started"
        m["Programa"] := "Program"
        m["Programa · reciente"] := "Program · recent"
        m["Comando propio"] := "Custom command"
        m["Carpeta"] := "Folder"
        m["Archivo"] := "File"
        m["Mayús+Supr"] := "Shift+Del"
        m["Ajustes (Ctrl+,)"] := "Settings (Ctrl+,)"
        m["Cerrar (Esc)"] := "Close (Esc)"
        m["Elegir un archivo"] := "Choose a file"
        m["Nuevo comando"] := "New command"
        m["Cambiar el comando"] := "Edit command"
        m["Al escribir el nombre, se abre lo que elijas."] := "When you type the name, what you choose opens."
        m["Archivo…"] := "File…"
        m["Carpeta…"] := "Folder…"
        m["Nombre (sin espacios)"] := "Name (no spaces)"
        m["Qué abre (para abrir varias cosas, separalas con | )"] := "What it opens (to open several things, separate them with | )"
        m["Parámetros, si hacen falta"] := "Parameters, if needed"
        m["Elegí la carpeta"] := "Choose the folder"
        m["Elegí qué va a abrir"] := "Choose what it opens"
        m["Falta el nombre: es lo que vas a escribir para abrirlo."] := "The name is missing: it's what you'll type to open it."
        m["El nombre no puede tener espacios ni los signos \ / : * ? `" < > |"] := "The name can't have spaces or the characters \ / : * ? `" < > |"
        m["Falta elegir qué abre."] := "Choose what it opens."
        m["No se pudo guardar"] := "Couldn't save"
        m["Volver"] := "Back"
        m["Solo se borra el comando. Lo que abría queda donde está."] := "Only the command is deleted. What it opened stays where it is."
        m["Borrar"] := "Delete"
        m["Escribí el nombre de un programa, una carpeta, un documento o una página web."] := "Type the name of a program, folder, document or web page."
        m["Por ejemplo: cmd, %temp% o google.com"] := "For example: cmd, %temp% or google.com"
        m["Examinar…"] := "Browse…"
        m["Como administrador"] := "As administrator"
        m["Abrir"] := "Open"
        m["Abrir como administrador"] := "Open as administrator"
        m["Abrir ubicación"] := "Open file location"
        m["Quitar del historial"] := "Remove from history"
        m["Comandos propios"] := "Custom commands"
        m["Una palabra que abre lo que quieras. También podés soltar un archivo en esta ventana."] := "A word that opens whatever you want. You can also drop a file on this window."
        m["Agregar comando"] := "Add command"
        m["Atajo y arranque"] := "Shortcut and startup"
        m["Abrir con Win+R"] := "Open with Win+R"
        m["Reemplaza al Ejecutar de Windows"] := "Replaces the Windows Run box"
        m["Win+R abre el Ejecutar de Windows"] := "Win+R opens the Windows Run box"
        m["Iniciar con Windows"] := "Start with Windows"
        m["Necesario para que Win+R funcione desde que prendés la PC"] := "Needed for Win+R to work as soon as you turn on the PC"
        m["Ícono en la bandeja"] := "Tray icon"
        m["Junto al reloj, para abrirlo o cerrarlo con el mouse"] := "Next to the clock, to open or close it with the mouse"
        m["Usar mis programas"] := "Use my apps"
        m["calc, notepad y grabadora abren Calculadora, Bloc y Grabadora Moderna, si están instalados"] := "calc, notepad and grabadora open Calculadora, Bloc and Grabadora Moderna, if installed"
        m["Recordar lo que ejecuto"] := "Remember what I run"
        m["Para sugerirlo la próxima vez"] := "To suggest it next time"
        m["Buscar en internet"] := "Search the web"
        m["Lo que no es un comando, en el navegador"] := "What isn't a command, in the browser"
        m["Borrar el historial"] := "Clear history"
        m["Está vacío"] := "It's empty"
        m["Se borró el historial. Tus comandos propios siguen"] := "History cleared. Your custom commands are still there"
        m["Más"] := "More"
        m["Ejecutar de Windows"] := "Windows Run"
        m["El cuadro original, por si lo necesitás"] := "The original box, in case you need it"
        m["Cerrar Ejecutar Moderno"] := "Close Ejecutar Moderno"
        m["Win+R vuelve a abrir el de Windows hasta que lo abras otra vez"] := "Win+R opens the Windows one again until you open this one again"
        p.Push(["^No se pudo abrir (.+)\. Revisá el comando en Ajustes\.$", (m) => "Couldn't open " (m[1] = "nada" ? "anything" : m[1]) ". Check the command in Settings."])
        p.Push(["^Windows no encuentra «(.*)»\. Revisá que el nombre esté bien escrito\.$", "Windows can't find “$1”. Check that the name is spelled correctly."])
        p.Push(["^No se pudo abrir el navegador para buscar «(.*)»\.$", "Couldn't open the browser to search for “$1”."])
        p.Push(["^Buscar «(.*)»$", "Search “$1”"])
        p.Push(["^En (Google|Bing|DuckDuckGo)$", "On $1"])
        p.Push(["^Buscar en (Google|Bing|DuckDuckGo)$", "Search on $1"])
        p.Push(["^Ya hay un comando que se llama «(.*)»\.$", "There is already a command called “$1”."])
        p.Push(["^Listo: escribí «(.*)» en Ejecutar para abrirlo$", "Done: type “$1” in Run to open it"])
        p.Push(["^¿Borrar «(.*)»\?$", "Delete “$1”?"])
        p.Push(["^Enter para abrir «(.*)»$", "Enter to open “$1”"])
        p.Push(["^Se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "They apply instantly and are saved.  ·  Version $1"])
        p.Push(["^1 cosa que abriste\. No borra tus comandos propios$", "1 thing you opened. Doesn't delete your custom commands"])
        p.Push(["^(\d+) cosas que abriste\. No borra tus comandos propios$", "$1 things you opened. Doesn't delete your custom commands"])
        p.Push(["^(.*)Mayús(.*)$", (m) => (m[1] ~= "^(Ctrl\+|Alt\+)*$" ? m[1] "Shift" m[2] : m[0])])
        p.Push(["^Acrílico de Windows (\d+) \(compilación (\d+)\)$", "Windows $1 acrylic (build $2)"])
        p.Push(["^Esta versión de Windows \(compilación (\d+)\) no lo tiene: se usa el propio$", "This Windows version (build $1) doesn't have it: the app's own glass is used"])
        p.Push(["^Listo: se actualizó a la versión (.+)$", "Done: updated to version $1"])
        p.Push(["^GitHub no respondió bien \((.+)\)\. Probá más tarde$", "GitHub didn't respond properly ($1). Try again later"])
        p.Push(["^Hay una versión nueva, la (.+)\. Tocá el botón de arriba para actualizar$", "Version $1 is out. Click the button at the top to update"])
        p.Push(["^Versión (.+) disponible$", "Version $1 available"])
        p.Push(["^Versión (.+)$", "Version $1"])
        p.Push(["^Última búsqueda: (.+)$", "Last check: $1"])
        p.Push(["^Actualizar a la (.+)$", "Update to $1"])
        p.Push(["^Algo falló y quedó anotado: (.*)$", "Something went wrong and was logged: $1"])
        p.Push(["^Los cambios se aplican al instante y quedan guardados\.  ·  Versión (.+)$", "Changes apply instantly and are saved.  ·  Version $1"])
        p.Push(["^(\d+) %$", "$1 %"])
    }
}
; ══════════════════════════ APLICACIÓN ════════════════════════════════
class App {
    static nombre := "Ejecutar", version := "1.2.0", dir := A_AppData "\EjecutarModerno", interno := "EjecutarModerno·Principal"
    static vista := "edit", eds := Map(), foco := "cmd", hits := [], hitsN := [], clips := [], sobre := "", presion := ""
    static anim := Map(), scr := Map(), lim := Map(), limV := Map(), pop := 0, dlg := 0, avisoT := "", parpadeo := true, fijada := false
    static activa := true, arrastre := 0, tPrev := 0, cursorI := false, hwnd := 0, maxi := false, mx := 0, my := 0, dt := 16
    static sigue := false, animando := false, escUsada := 0, pintando := false, repinta := false, sucio := "todo", previo := "", rects := Map(), zona := 0
    static animV := true, escala := 100, dpi := 96, listo := false, visible := false
    ; ajustes
    static idioma := ""
    static winR := true, inicio := true, bandeja := false, mios := true, recordar := true, buscador := "Google"
    static motores := Map("Google", "https://www.google.com/search?q=", "Bing", "https://www.bing.com/search?q=", "DuckDuckGo", "https://duckduckgo.com/?q=")
    static buscadores := ["Google", "Bing", "DuckDuckGo", "No buscar"]
    ; datos
    static hist := [], cmds := [], progs := [], progsT := 0, sug := [], selI := 0, error := "", editando := "", ventanaW := 640, ventanaH := 470
    static Fallo(e, modo) {
        try FileAppend(A_Now "  " this.version "  " Type(e) ": " e.Message " | " e.Extra " | " e.What " L" e.Line "`n", this.dir "\errores.txt", "UTF-8")
        this.pintando := false, this.clips := []
        try SetTimer(() => this.Refresca(), -50)
        try this.Aviso("Algo falló y quedó anotado: " e.Message)
        return 1
    }
    static Falla(t) {
        throw Error(t)
    }

    ; ── Arranque ───────────────────────────────────────────────────────
    static Start() {
        try DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
        fondo := false
        for a in A_Args
            fondo := fondo || a = "/fondo"
        if this.PasaAOtra(fondo)
            ExitApp()
        WinSetTitle(this.interno, A_ScriptHwnd), OnMessage(0x4A, ObjBindMethod(this, "MCopia"))
        this.fGancho := ObjBindMethod(this, "Gancho"), OnMessage(0x218, ObjBindMethod(this, "MEnergia")), OnMessage(0x2B1, ObjBindMethod(this, "MSesion"))
        try DllCall("wtsapi32\WTSRegisterSessionNotification", "ptr", A_ScriptHwnd, "uint", 0)
        OnError(ObjBindMethod(this, "Fallo")), this.Lee(), Gfx.Init()
        this.gui := Gui("+Caption +MinimizeBox -DPIScale +0x02000000", Tr(this.nombre))
        this.gui.BackColor := "000000", this.hwnd := this.gui.Hwnd
        dpi := 0
        try dpi := DllCall("GetDpiForWindow", "ptr", this.hwnd, "uint")
        this.dpi := dpi ? dpi : A_ScreenDPI, Gfx.esc := this.dpi / 96 * this.escala / 100
        for par in [[0x0F, "MPinta"], [0x14, "MBorra"], [0x83, "MCalcula"], [0x84, "MZona"], [0x86, "MActivaNC"], [0x85, "MSinMarco"], [0xAE, "MSinMarco"], [0xAF, "MSinMarco"], [0x112, "MSistema"], [0x03, "MMovida"], [0x46, "MUbica"], [0x47, "MPosCambiada"], [0x05, "MTam"], [0x06, "MActiva"]
            , [0x200, "MMueve"], [0x2A3, "MSale"], [0x2A2, "MSale"], [0x201, "MBaja"], [0x203, "MBaja"], [0x202, "MSube"], [0x204, "MDer"], [0x20A, "MRueda"]
            , [0x100, "MTecla"], [0x104, "MTecla"], [0x102, "MLetra"], [0x20, "MCursor"], [0x0C, "MSinRepinte"], [0x80, "MSinRepinte"], [0x2E0, "MDpi"], [0x1A, "MCambio"], [0x215, "MSuelta"]]
            OnMessage(par[1], ObjBindMethod(this, par[2]), 3)
        this.Cubre(true)                                     ; antes del primer cálculo y del material
        this.gui.OnEvent("Close", (*) => (this.Oculta(), 1)), this.gui.OnEvent("DropFiles", (g, c, L, *) => this.Suelta(L))
        OnExit(ObjBindMethod(this, "Sale"))
        for k in ["cmd", "cnom", "cdes", "cpar"]
            this.eds[k] := Ed()
        if fondo                                            ; arranca escondido (con Windows o tras instalar): el material se
            Tema.Arma(), this.temaPend := true              ; aplica al mostrarlo. Si se aplica a una ventana escondida, Windows 11
        else                                                ; puede dibujar su contorno igual, como un fantasma
            Tema.Aplica(this.hwnd)
        this.Icono()
        for k, m in Map("fCuadro", "Refresca", "fAnima", "Anima", "fAviso", "FinAviso", "fAyuda", "Ayuda", "fMuestra", "Muestra", "fProgs", "Escanea")
            this.%k% := ObjBindMethod(this, m)
        this.gui.Show("Hide")
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x37)
        this.Ubica()
        this.LeeHist(), this.LeeCmds(), this.listo := true, this.Sugiere()
        this.PonWinR(), this.PonInicio(), this.PonBandeja()
        SetTimer(ObjBindMethod(this, "Late"), 530), SetTimer(this.fProgs, -1500)
        Actualiza.Ini("EjecutarModerno")
        if !fondo
            this.Muestra()
    }
    static PuedeCerrar() {
        if this.dlg
            this.Muestra(), this.Aviso("Primero respondé la pregunta que está abierta")
        return !this.dlg
    }
    static CierraYa() => ExitApp()
    static Sale(*) {
        try this.GuardaCfg()
    }
    ; si ya está abierto, lo muestra y esta copia se cierra
    static PasaAOtra(fondo) {
        DllCall("CreateMutexW", "ptr", 0, "int", 0, "wstr", "EjecutarModerno_Unico", "ptr")
        if (A_LastError != 183)
            return false
        if fondo                                            ; al iniciar Windows ya estaba abierto: no hace falta nada
            return true
        h := 0
        loop 50 {
            if (h := DllCall("FindWindowW", "wstr", "AutoHotkey", "wstr", this.interno, "ptr"))
                break
            Sleep(100)
        }
        if h {
            DllCall("GetWindowThreadProcessId", "ptr", h, "uint*", &pid := 0), DllCall("AllowSetForegroundWindow", "uint", pid)
            cd := Buffer(24, 0), NumPut("ptr", 0x454A4543, cd), DllCall("SendMessageTimeoutW", "ptr", h, "uint", 0x4A, "ptr", 0, "ptr", cd, "uint", 2, "uint", 5000, "ptr*", 0)
        }
        return true
    }
    static MCopia(w, l, m, h) {
        if (NumGet(l, 0, "ptr") != 0x454A4543 || !this.listo)
            return
        SetTimer(this.fMuestra, -1)
        return 1
    }
    static Icono() {
        try {
            if A_IsCompiled {
                h1 := LoadPicture(A_ScriptFullPath, "Icon1 w32 h32", &t), h2 := LoadPicture(A_ScriptFullPath, "Icon1 w16 h16", &t)
                SendMessage(0x80, 1, h1, , this.hwnd), SendMessage(0x80, 0, h2, , this.hwnd)
            } else if FileExist(A_ScriptDir "\EjecutarModerno.ico") {
                TraySetIcon(A_ScriptDir "\EjecutarModerno.ico")
                SendMessage(0x80, 1, LoadPicture(A_ScriptDir "\EjecutarModerno.ico", "w32 h32", &t), , this.hwnd)
            }
        }
    }
    static Ent(v, d, a, b) => IsInteger(v) ? Max(a, Min(b, Integer(v))) : d

    ; ── Mostrar y ocultar ──────────────────────────────────────────────
    static Ubica() {                                        ; abajo a la izquierda, como el de Windows
        MonitorGetWorkArea(MonitorGetPrimary(), &ml, &mt, &mr, &mb)
        try {
            CoordMode("Mouse", "Screen"), MouseGetPos(&px, &py)
            loop MonitorGetCount() {
                MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
                if (px >= l && px < r && py >= t && py < b)
                    ml := l, mt := t, mr := r, mb := b
            }
        }
        w := Min(Round(this.ventanaW * Gfx.esc), mr - ml), h := Min(Round(this.ventanaH * Gfx.esc), mb - mt), m := Round(12 * Gfx.esc)
        DllCall("SetWindowPos", "ptr", this.hwnd, "ptr", 0, "int", ml + m, "int", mb - h - m, "int", w, "int", h, "uint", 0x14)
    }
    static Muestra(*) {
        if !this.listo
            return
        if !this.visible {
            this.vista := "edit", this.pop := 0, this.error := "", this.Ubica()
            e := this.eds["cmd"], e.a := 0, e.c := StrLen(e.t)                 ; lo último queda escrito y elegido, como en Windows
            this.foco := "cmd", this.Sugiere(), this.scr["lista"] := 0
            if (A_TickCount - this.progsT > 300000)
                SetTimer(this.fProgs, -300)
            SetTimer(() => Actualiza.AlVolver(), -800)
        }
        if DllCall("IsIconic", "ptr", this.hwnd)
            DllCall("ShowWindow", "ptr", this.hwnd, "int", 9)
        if this.temaPend                                    ; cambió el tema de Windows mientras estaba escondida
            this.temaPend := false, Tema.Aplica(this.hwnd)
        if !this.visible {
            this.visible := true
            this.Presenta()
        } else
            this.Refresca()
        if (this.idioma = "" && !this.dlg)                  ; la primera vez que se abre: que elija el idioma
            SetTimer(() => this.EligeIdioma(), -300)
        DllCall("SetForegroundWindow", "ptr", this.hwnd)
        if !WinActive("ahk_id " this.hwnd)                  ; Windows a veces no deja pasar adelante
            try WinActivate("ahk_id " this.hwnd)
    }
    static Cubre(si) {                                       ; DWMWA_CLOAK
        try DllCall("dwmapi\DwmSetWindowAttribute", "ptr", this.hwnd, "uint", 13, "int*", si ? 1 : 0, "uint", 4)
    }
    static Oculta(*) {
        if this.dlg
            return
        this.pop := 0, this.Ayuda(0), this.Cubre(true), DllCall("ShowWindow", "ptr", this.hwnd, "int", 0), this.visible := false, this.vista := "edit"
        try this.GuardaCfg()
        SetTimer(ObjBindMethod(Gfx, "Recorta"), -1500)     ; escondida, esperando Win+R: casi no necesita memoria
    }
    static Alterna(*) => this.visible && WinActive("ahk_id " this.hwnd) ? this.Oculta() : this.Muestra()
    static Termina(*) => ExitApp()
    static AbreWindows(*) {                                 ; el cuadro original de Windows
        this.Oculta()
        try ComObject("Shell.Application").FileRun()
    }
    static PonWinR() {
        try Hotkey("$#r", this.fMuestra, this.winR ? "On" : "Off")
        SetTimer(this.fGancho, this.winR ? 60000 : 0)
    }
    ; Windows a veces desactiva el gancho del teclado sin avisar (por ejemplo, al suspender la PC):
    ; el programa sigue abierto pero no se entera de Win+R. Así que se vuelve a poner cada tanto.
    static Gancho(*) {
        if !this.winR
            return
        try InstallKeybdHook(true, true)
        SetTimer(this.fGancho, 60000)                       ; y sigue cada un minuto
    }
    static MEnergia(w, *) {                                 ; volvió de la suspensión
        if (w = 7 || w = 18)
            SetTimer(this.fGancho, -2000), SetTimer(() => this.PonWinR(), -2500)
    }
    static MSesion(w, *) {                                  ; se desbloqueó la sesión
        if (w = 8)
            SetTimer(this.fGancho, -1000)
    }
    static Clave => "HKCU\Software\Microsoft\Windows\CurrentVersion\Run"
    static PonInicio() {
        if !A_IsCompiled                                    ; solo la versión instalada se anota para arrancar con Windows
            return
        v := '"' A_ScriptFullPath '" /fondo', ya := RegRead(this.Clave, "EjecutarModerno", "")
        try {
            if (this.inicio && ya != v)
                RegWrite(v, "REG_SZ", this.Clave, "EjecutarModerno")
            else if (!this.inicio && ya != "")
                RegDelete(this.Clave, "EjecutarModerno")
        }
    }
    static EligeIdioma() {
        a := [["Español", () => this.PonIdioma(1)], ["English", () => this.PonIdioma(2)]]
        if (Lengua.Sistema() = "en")                        ; el de Windows va primero, resaltado
            a := [a[2], a[1]]
        this.Pregunta("Idioma · Language", "Elegí el idioma del programa. Lo podés cambiar en Ajustes.`nChoose the language for the app. You can change it in Settings.", a)
    }
    static PonIdioma(i) {
        this.idioma := Lengua.codigos[i], Lengua.Pon(this.idioma), this.GuardaCfg(), this.PonBandeja(), WinSetTitle(Tr(this.nombre), this.hwnd), this.Sugiere(), this.Refresca()
    }
    static PonBandeja() {
        A_TrayMenu.Delete()
        A_TrayMenu.Add(Tr("Abrir Ejecutar"), this.fMuestra), A_TrayMenu.Add(Tr("Ajustes"), (*) => (this.Muestra(), this.Ajustes())), A_TrayMenu.Add()
        A_TrayMenu.Add(Tr("Salir"), (*) => ExitApp()), A_TrayMenu.Default := Tr("Abrir Ejecutar"), A_TrayMenu.ClickCount := 1
        A_IconTip := "Ejecutar Moderno (Win+R)"
        try TraySetIcon(A_IsCompiled ? A_ScriptFullPath : A_ScriptDir "\EjecutarModerno.ico")
        A_IconHidden := !this.bandeja
    }

    ; ── Ajustes y datos ────────────────────────────────────────────────
    static llaves := Map("winR", 1, "inicio", 1, "bandeja", 0, "mios", 1, "recordar", 1, "animV", 1)
    static Lee() {
        f := this.dir "\config.ini", L := (k, d) => IniRead(f, "general", k, d)
        this.idioma := L("idioma", ""), Lengua.Pon(this.idioma = "" ? Lengua.Sistema() : this.idioma)   ; vacío: todavía no lo eligió
        Tema.motor := L("motor", "Automático"), Tema.motor := Tema.motor = "Windows" || Tema.motor = "Fondo de pantalla" ? Tema.motor : "Automático", Tema.material := L("material", "Acrílico"), Tema.modo := L("tema", "Sistema"), Tema.acento := L("acento", "Sistema"), Tema.intens := L("intensidad", "Normal"), Tema.tono := L("tono", "") = "Grafito" ? "Grafito" : "Predeterminado"
        Tema.material := Tema.materiales[this.Ind(Tema.materiales, Tema.material, 3)]
        Tema.LeeVidrio(L)
        if (Tema.acento != "Sistema" && !Tema.colores.Has(Tema.acento))
            Tema.acento := "Sistema"
        Gfx.letra := L("letra", "Nítido"), this.escala := this.Ent(L("interfaz", 100), 100, 90, 125)
        for k, d in this.llaves
            this.%k% := L(k, d) = 1
        this.ultimo := L("ultimo", ""), this.buscador := this.buscadores[this.Ind(this.buscadores, L("buscador", "Google"))]
    }
    static ultimo := ""
    static GuardaCfg() {
        f := this.dir "\config.ini", DirCreate(this.dir)
        if !FileExist(f)
            FileAppend("", f, "UTF-16")
        d := Map("motor", Tema.motor, "material", Tema.material, "tema", Tema.modo, "acento", Tema.acento, "intensidad", Tema.intens, "tono", Tema.tono, "letra", Gfx.letra, "interfaz", this.escala
            , "ultimo", this.recordar ? this.eds["cmd"].t : "", "buscador", this.buscador, "idioma", this.idioma)
        for k in this.llaves
            d[k] := this.%k% ? 1 : 0
        Tema.GuardaVidrio(d)
        for k, v in d
            IniWrite(v, f, "general", k)
    }
    ; lo que ya se ejecutó. La primera vez trae lo que había en el Ejecutar de Windows
    static LeeHist() {
        f := this.dir "\historial.txt", this.hist := []
        if FileExist(f) {
            try loop parse FileRead(f, "UTF-8"), "`n", "`r"
                if (A_LoopField != "")
                    this.hist.Push(A_LoopField)
        } else {
            k := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\RunMRU"
            try loop parse RegRead(k, "MRUList", "")
                if ((v := RegExReplace(RegRead(k, A_LoopField, ""), "\\1$")) != "")
                    this.hist.Push(v)
            this.GuardaHist()
        }
        this.eds["cmd"].t := this.recordar ? this.ultimo : "", this.eds["cmd"].c := this.eds["cmd"].a := StrLen(this.eds["cmd"].t)
    }
    static GuardaHist() {
        s := ""
        for h in this.hist
            s .= h "`n"
        try DirCreate(this.dir), FileOpen(this.dir "\historial.txt", "w", "UTF-8").Write(s)
    }
    static Anota(t) {
        if !this.recordar
            return
        for h in this.hist
            if (h = t) {
                this.hist.RemoveAt(A_Index)
                break
            }
        this.hist.InsertAt(1, t)
        while this.hist.Length > 60
            this.hist.Pop()
        this.GuardaHist()
    }
    static Olvida(t) {
        for h in this.hist
            if (h = t) {
                this.hist.RemoveAt(A_Index), this.GuardaHist(), this.Sugiere(), this.Refresca()
                return
            }
    }
    ; comandos propios: nombre, qué abre y parámetros, separados por tabulación
    static LeeCmds() {
        this.cmds := []
        try loop parse FileRead(this.dir "\comandos.txt", "UTF-8"), "`n", "`r" {
            q := StrSplit(A_LoopField, "`t")
            if (q.Length >= 2 && q[1] != "")
                this.cmds.Push({nom: q[1], des: q[2], par: q.Length > 2 ? q[3] : ""})
        }
    }
    static GuardaCmds() {
        s := ""
        for c in this.cmds
            s .= c.nom "`t" c.des "`t" c.par "`n"
        try DirCreate(this.dir), FileOpen(this.dir "\comandos.txt", "w", "UTF-8").Write(s)
    }
    static Cmd(n) {
        for c in this.cmds
            if (c.nom = n)
                return c
        return 0
    }
    ; los programas del menú Inicio, para sugerirlos por su nombre
    static Escanea(*) {
        L := [], vis := Map()
        for d in [A_Programs, A_ProgramsCommon]
            loop files d "\*.lnk", "R" {
                n := RegExReplace(A_LoopFileName, "i)\.lnk$")
                if (vis.Has(n) || n ~= "i)^(desinstalar|uninstall|léame|readme|ayuda|help)\b|\b(uninstall|desinstalar)\b")
                    continue
                vis[n] := 1, L.Push({nom: n, ruta: A_LoopFileFullPath})
            }
        this.progs := L, this.progsT := A_TickCount
        if this.visible
            this.Sugiere(), this.Refresca()
    }
    ; los programas de EsqueletonBX, si están instalados, se abren en lugar de los de Windows
    static Mio(n) {
        static m := Map("calc", ["Calculadora Moderna", "CalculadoraModerna"], "calculadora", ["Calculadora Moderna", "CalculadoraModerna"], "notepad", ["Bloc Moderno", "BlocModerno"]
            , "bloc", ["Bloc Moderno", "BlocModerno"], "grabadora", ["Grabadora Moderna", "GrabadoraModerna"], "soundrecorder", ["Grabadora Moderna", "GrabadoraModerna"])
        if (!this.mios || !m.Has(n))
            return ""
        r := EnvGet("LOCALAPPDATA") "\Programs\" m[n][1] "\" m[n][2] ".exe"
        return FileExist(r) ? r : ""
    }

    ; ── Ejecutar ───────────────────────────────────────────────────────
    static Expande(s) {
        n := DllCall("ExpandEnvironmentStringsW", "str", s, "ptr", 0, "uint", 0), b := Buffer(n * 2 + 2)
        DllCall("ExpandEnvironmentStringsW", "str", s, "ptr", b, "uint", n)
        return StrGet(b)
    }
    ; devuelve lo que hay que pasarle a Windows
    static Resuelve(s) {
        s := Trim(s), p := RegExMatch(s, "^(\S+)\s*(.*)$", &g) ? g : 0, pal := p ? p[1] : s, resto := p ? p[2] : ""
        if (c := this.Cmd(pal)) {
            d := this.Expande(c.des), a := Trim(c.par " " resto)
            return (FileExist(d) || d ~= "\s" ? '"' d '"' : d) (a = "" ? "" : " " a)
        }
        if (r := this.Mio(StrLower(pal)))
            return '"' r '"' (resto = "" ? "" : " " resto)
        e := this.Expande(s)
        if (FileExist(e) && InStr(e, " "))                   ; una ruta con espacios va entre comillas
            return '"' e '"'
        if (!FileExist(e) && e ~= "i)^(www\.)?[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}(/\S*)?$" && !(e ~= "i)\.(exe|msc|cpl|bat|cmd|lnk|txt|ini|ps1|vbs)$"))
            return "https://" e                              ; una dirección web sin http
        return e
    }
    static Ejecuta(admin := false, t := "", web := false) {
        campo := t = ""
        if campo {
            if (this.selI && this.selI <= this.sug.Length)
                o := this.sug[this.selI], t := o.t, web := o.tipo = "web", campo := false
            else
                t := this.eds["cmd"].t
        }
        t := Trim(t), this.error := ""
        if (t = "")
            return
        if web
            return this.Busca1(t)
        p := RegExMatch(t, "^\S+", &g) ? g[0] : t
        if ((c := this.Cmd(p)) && InStr(c.des, "|")) {       ; un comando que abre varias cosas
            mal := "", n := 0, r := ""
            for x in StrSplit(c.des, "|", " `t")
                if (x != "") {
                    if (r := this.Lanza(this.Resuelve(x), admin)) = "cancela"
                        break
                    else if r
                        mal .= (mal = "" ? "" : ", ") "«" x "»"
                    else
                        n++
                }
            if (mal != "" || !n) {
                this.error := r = "cancela" ? "Se canceló: no se dieron los permisos de administrador" : "No se pudo abrir " (mal = "" ? "nada" : mal) ". Revisá el comando en Ajustes."
                return (n ? this.Anota(t) : 0, this.Refresca())
            }
            return (this.eds["cmd"].Pon(t), this.Anota(t), this.Oculta())
        }
        if (r := this.Lanza(this.Resuelve(t), admin)) {
            if (r != "cancela" && campo && !admin && this.buscador != "No buscar" && !(t ~= "^[a-zA-Z]:\\|^\\\\"))
                return this.Busca1(t)                       ; no es un comando: lo busca en internet
            this.error := r = "cancela" ? "Se canceló: no se dieron los permisos de administrador" : "Windows no encuentra «" t "». Revisá que el nombre esté bien escrito."
            return this.Refresca()
        }
        this.eds["cmd"].Pon(t), this.Anota(t), this.Oculta()
    }
    static Lanza(cmd, admin) {                              ; "" si abrió, "cancela" o "mal" si no
        try Run((admin ? "*RunAs " : "") cmd, this.Desde(cmd))
        catch Error as e
            return A_LastError = 1223 || InStr(e.Message, "1223") || InStr(e.Message, "cancel") ? "cancela" : "mal"
        return ""
    }
    static Busca1(t) {
        try Run(this.motores[this.buscador] this.Codifica(t))
        catch {
            this.error := "No se pudo abrir el navegador para buscar «" t "».", this.Refresca()
            return
        }
        this.eds["cmd"].Pon(t), this.Oculta()
    }
    static Codifica(s) {                                    ; para poner un texto en una dirección web
        b := Buffer(StrPut(s, "UTF-8")), StrPut(s, b, "UTF-8"), r := ""
        loop b.Size - 1 {
            c := NumGet(b, A_Index - 1, "UChar")
            r .= c >= 0x30 && c <= 0x39 || c >= 0x41 && c <= 0x5A || c >= 0x61 && c <= 0x7A || c = 0x2D || c = 0x2E || c = 0x5F || c = 0x7E ? Chr(c) : c = 0x20 ? "+" : Format("%{:02X}", c)
        }
        return r
    }
    static Desde(cmd) {                                     ; un programa arranca desde su carpeta, como con un acceso directo
        f := RegExMatch(cmd, '^"([^"]+)"', &m) ? m[1] : cmd
        if (!InStr(FileExist(f), "D") && FileExist(f) && RegExMatch(f, "i)\.(exe|bat|cmd|com)$")) {
            SplitPath(f, , &d)
            return d
        }
        return EnvGet("USERPROFILE")
    }
    static Examina(*) {
        this.gui.Opt("+OwnDialogs")
        r := FileSelect(3, EnvGet("USERPROFILE"), Tr("Examinar"), Tr("Programas y documentos (*.exe; *.lnk; *.bat; *.cmd; *.msc; *.txt; *.pdf)"))
        if (r = "")
            return
        e := this.eds["cmd"], e.Pon(InStr(r, " ") ? '"' r '"' : r), this.foco := "cmd", this.Sugiere(), this.Refresca()
    }

    ; ── Sugerencias ────────────────────────────────────────────────────
    static conocidos := [["cmd", "Símbolo del sistema"], ["powershell", "PowerShell"], ["wt", "Terminal de Windows"], ["control", "Panel de control"], ["ms-settings:", "Configuración"]
        , ["ms-settings:windowsupdate", "Windows Update"], ["taskmgr", "Administrador de tareas"], ["regedit", "Editor del Registro"], ["msconfig", "Configuración del sistema"]
        , ["appwiz.cpl", "Programas y características"], ["ncpa.cpl", "Conexiones de red"], ["sysdm.cpl", "Propiedades del sistema"], ["devmgmt.msc", "Administrador de dispositivos"]
        , ["diskmgmt.msc", "Administración de discos"], ["services.msc", "Servicios"], ["eventvwr", "Visor de eventos"], ["compmgmt.msc", "Administración de equipos"], ["taskschd.msc", "Programador de tareas"]
        , ["gpedit.msc", "Directivas de grupo"], ["lusrmgr.msc", "Usuarios y grupos locales"], ["netplwiz", "Cuentas de usuario"], ["mmsys.cpl", "Sonido"], ["main.cpl", "Mouse"], ["desk.cpl", "Pantalla"]
        , ["timedate.cpl", "Fecha y hora"], ["powercfg.cpl", "Opciones de energía"], ["firewall.cpl", "Firewall de Windows"], ["inetcpl.cpl", "Opciones de Internet"], ["intl.cpl", "Región"]
        , ["joy.cpl", "Controles de juego"], ["sndvol", "Mezclador de volumen"], ["resmon", "Monitor de recursos"], ["perfmon", "Monitor de rendimiento"], ["optionalfeatures", "Características de Windows"]
        , ["rstrui", "Restaurar sistema"], ["mdsched", "Diagnóstico de memoria"], ["winver", "Versión de Windows"], ["dxdiag", "Diagnóstico de DirectX"], ["msinfo32", "Información del sistema"]
        , ["cleanmgr", "Liberador de espacio en disco"], ["dfrgui", "Optimizar unidades"], ["mstsc", "Escritorio remoto"], ["osk", "Teclado en pantalla"], ["magnify", "Lupa"], ["charmap", "Mapa de caracteres"]
        , ["mspaint", "Paint"], ["notepad", "Bloc de notas"], ["calc", "Calculadora"], ["explorer", "Explorador de archivos"], ["snippingtool", "Recortes"], ["%temp%", "Archivos temporales"]
        , ["%appdata%", "Datos de programas (Roaming)"], ["%localappdata%", "Datos de programas (Local)"], ["shell:startup", "Programas que arrancan con Windows"], ["shell:appsfolder", "Todas las aplicaciones"]
        , ["shell:sendto", "Menú Enviar a"], ["shell:recent", "Archivos recientes"], ["shell:downloads", "Descargas"], [".", "Tu carpeta de usuario"], ["shutdown /r /t 0", "Reiniciar ahora"]]
    static Sugiere() {
        t := Trim(this.eds["cmd"].t), L := [], vis := Map(), this.selI := 0
        Mete(o) {
            k := (o.tipo = "web" ? "?" : "") StrLower(o.t)
            if !vis.Has(k)
                vis[k] := 1, L.Push(o)
        }
        if (t = "") {
            for h in this.hist
                Mete(this.ItemHist(h))
            if !L.Length
                for q in [["cmd", "Símbolo del sistema"], ["control", "Panel de control"], ["%temp%", "Archivos temporales"], ["msconfig", "Configuración del sistema"]]
                    Mete({t: q[1], nom: q[1], det: q[2], tipo: "cmd"})
            this.sug := L, this.titSug := this.hist.Length ? "Recientes" : "Para empezar"
            return
        }
        this.titSug := ""
        p := RegExMatch(t, "^\S+", &g) ? g[0] : t, dos := StrLen(t) >= 2
        for c in this.cmds
            if (InStr(c.nom, p) = 1)
                Mete({t: c.nom, nom: c.nom, det: c.des, tipo: "propio"})
        if this.mios
            for n in ["calc", "notepad", "grabadora"]
                if (InStr(n, p) = 1 && (r := this.Mio(n)))
                    Mete({t: n, nom: n, det: RegExReplace(r, ".*\\|\.exe$") = "CalculadoraModerna" ? "Calculadora Moderna" : InStr(r, "Bloc") ? "Bloc Moderno" : "Grabadora Moderna", tipo: "mio"})
        for h in this.hist                                  ; los accesos directos se comparan por su nombre, no por la ruta (C:\...)
            if (InStr(this.NomHist(h), t) = 1)
                Mete(this.ItemHist(h))
        this.Rutas(t, Mete)
        for q in this.conocidos
            if (InStr(q[1], t) = 1 || dos && InStr(q[2], t))
                Mete({t: q[1], nom: q[1], det: q[2], tipo: "cmd"})
        if dos
            for o in this.progs
                if (InStr(o.nom, t) = 1 || InStr(o.nom, " " t))
                    Mete({t: o.ruta, nom: o.nom, det: "Programa", tipo: "prog"})
        if dos
            for h in this.hist
                if InStr(this.NomHist(h), t)
                    Mete(this.ItemHist(h))
        while L.Length > 39
            L.Pop()
        if (this.buscador != "No buscar" && !(t ~= "i)^([a-z]:\\|\\\\|%|shell:|ms-settings:)"))
            Mete({t: t, nom: "Buscar «" t "»", det: "En " this.buscador, tipo: "web"})
        this.sug := L
    }
    static titSug := ""
    ; la ruta de lo que abre una sugerencia, para su ícono y para «Abrir ubicación»
    static RutaDe(o) {
        if o.HasOwnProp("ruta")
            return o.ruta
        r := ""
        switch o.tipo {
            case "web":
            case "mio": r := this.Mio(o.t)
            case "propio":
                if ((c := this.Cmd(o.t)) && !InStr(c.des, "|"))
                    r := this.Expande(c.des)
            default:
                r := this.Expande(Trim(o.t, '"'))
                if (r = ".")
                    r := EnvGet("USERPROFILE")
                if !(r ~= "^[a-zA-Z]:\\|^\\\\") || !FileExist(r) {
                    w := RegExReplace(o.t, "\s.*"), r := ""
                    if ((c := this.Cmd(w)) && !InStr(c.des, "|"))
                        r := this.Expande(c.des)
                    else if (m := this.Mio(StrLower(w)))
                        r := m
                    else if (w ~= "^[\w.-]+$" && !InStr(o.t, " "))
                        r := this.Busca2(w)
                }
        }
        o.ruta := r != "" && FileExist(r) ? r : ""
        return o.ruta
    }
    static Busca2(w) {                                      ; dónde está un programa que se abre solo por su nombre
        x := w ~= "\.\w{2,4}$" ? w : w ".exe"
        for k in ["HKCU", "HKLM"]
            try if ((r := Trim(RegRead(k "\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\" x), '"')) != "" && FileExist(r))
                return r
        for d in [A_WinDir "\System32\", A_WinDir "\"]
            for f in [d w, d x]
                if (FileExist(f) && !InStr(FileExist(f), "D"))
                    return f
        return ""
    }
    static icos := Map(), icoCola := []
    static DibIco(o, x, y) {                                ; el ícono real del programa o archivo, o el dibujo si no tiene
        P := Tema.P, r := this.RutaDe(o)
        if (r != "") {
            if !this.icos.Has(r) {
                this.icos[r] := -1, this.icoCola.Push(r)
                if (this.icoCola.Length = 1)
                    SetTimer(ObjBindMethod(this, "CargaIcos"), -1)
            }
            if ((b := this.icos[r]) > 0) {
                try {
                    DllCall("gdiplus\GdipSetInterpolationMode", "ptr", Gfx.g, "int", 7)
                    DllCall("gdiplus\GdipDrawImageRect", "ptr", Gfx.g, "ptr", b, "float", x - 2, "float", y - 2, "float", 22, "float", 22)
                    return
                } catch                                     ; un ícono roto no puede dejar la ventana vacía
                    this.icos[r] := 0
            }
        }
        Gfx.Icono(this.dibTipo.Get(o.tipo, "term"), x, y, 18, o.tipo = "propio" || o.tipo = "mio" ? P.acento : P.texto2, 1.4)
    }
    static CargaIcos() {                                    ; de a poco, para no trabar la escritura
        t0 := A_TickCount, hubo := false
        while (this.icoCola.Length && A_TickCount - t0 < 30)
            r := this.icoCola.RemoveAt(1), this.icos[r] := this.LeeIco(r), hubo := true
        if this.icoCola.Length
            SetTimer(ObjBindMethod(this, "CargaIcos"), -15)
        if (hubo && this.visible && this.vista = "edit")
            this.Refresca()
    }
    static LeeIco(r) {
        n := 32, sfi := Buffer(A_PtrSize + 688, 0)
        if !DllCall("shell32\SHGetFileInfoW", "wstr", r, "uint", 0, "ptr", sfi, "uint", sfi.Size, "uint", 0x100) || !(hi := NumGet(sfi, 0, "ptr"))
            return 0
        b := 0, dc := DllCall("CreateCompatibleDC", "ptr", 0, "ptr"), bi := Buffer(40, 0)
        NumPut("uint", 40, "int", n, "int", -n, "ushort", 1, "ushort", 32, bi)
        hb := DllCall("CreateDIBSection", "ptr", dc, "ptr", bi, "uint", 0, "ptr*", &bits := 0, "ptr", 0, "uint", 0, "ptr")
        viejo := DllCall("SelectObject", "ptr", dc, "ptr", hb, "ptr")
        DllCall("DrawIconEx", "ptr", dc, "int", 0, "int", 0, "ptr", hi, "int", n, "int", n, "uint", 0, "ptr", 0, "uint", 3)
        alfa := false
        loop n * n
            if NumGet(bits, A_Index * 4 - 1, "UChar") {
                alfa := true
                break
            }
        if alfa {                                           ; imagen con memoria propia: el dibujo de Windows se borra enseguida
            DllCall("gdiplus\GdipCreateBitmapFromScan0", "int", n, "int", n, "int", 0, "int", 0xE200B, "ptr", 0, "ptr*", &b)
            r4 := Buffer(16, 0), NumPut("int", n, "int", n, r4, 8), bd := Buffer(16 + 2 * A_PtrSize, 0)
            if (b && !DllCall("gdiplus\GdipBitmapLockBits", "ptr", b, "ptr", r4, "uint", 2, "int", 0xE200B, "ptr", bd)) {
                pas := NumGet(bd, 8, "int"), dst := NumGet(bd, 16, "ptr")
                loop n
                    DllCall("RtlMoveMemory", "ptr", dst + (A_Index - 1) * pas, "ptr", bits + (A_Index - 1) * n * 4, "uptr", n * 4)
                DllCall("gdiplus\GdipBitmapUnlockBits", "ptr", b, "ptr", bd)
            } else if b
                DllCall("gdiplus\GdipDisposeImage", "ptr", b), b := 0
        } else                                              ; íconos viejos, sin transparencia propia
            DllCall("gdiplus\GdipCreateBitmapFromHICON", "ptr", hi, "ptr*", &b)
        DllCall("SelectObject", "ptr", dc, "ptr", viejo), DllCall("DeleteObject", "ptr", hb), DllCall("DeleteDC", "ptr", dc), DllCall("DestroyIcon", "ptr", hi)
        return b
    }
    static Ubicacion(r) {
        if (r ~= "i)\.lnk$") {
            try FileGetShortcut(r, &d)
            if (IsSet(d) && d != "" && FileExist(d))
                r := d
        }
        try Run('explorer.exe /select,"' r '"')
    }
    static NomHist(h) => h ~= "i)\.lnk$" ? RegExReplace(h, "i)^.*\\|\.lnk$") : h
    static ItemHist(h) {
        if (h ~= "i)\.lnk$")
            return {t: h, nom: RegExReplace(h, "i)^.*\\|\.lnk$"), det: "Programa · reciente", tipo: "hist"}
        c := this.Cmd(RegExReplace(h, "\s.*"))
        for q in this.conocidos
            if (q[1] = h)
                return {t: h, nom: h, det: q[2], tipo: "hist"}
        return {t: h, nom: h, det: c ? "Comando propio" : "", tipo: "hist"}
    }
    ; carpetas y archivos mientras se escribe una ruta
    static Rutas(t, Mete) {
        e := this.Expande(t)
        if !(e ~= "^[a-zA-Z]:\\|^\\\\[^\\]+\\[^\\]+\\")
            return
        i := InStr(t, "\", , -1), j := InStr(e, "\", , -1), base := SubStr(t, 1, i), dir := SubStr(e, 1, j), pre := SubStr(e, j + 1)
        if !DirExist(dir)
            return
        n := 0, A := []
        try loop files dir pre "*", "FD" {
            if (A_LoopFileAttrib ~= "[HS]")
                continue
            A.Push({t: base A_LoopFileName, nom: A_LoopFileName, det: InStr(A_LoopFileAttrib, "D") ? "Carpeta" : "Archivo", tipo: InStr(A_LoopFileAttrib, "D") ? "carpeta" : "archivo"})
            if (++n >= 30)
                break
        }
        for o in A
            if (o.tipo = "carpeta")
                Mete(o)
        for o in A
            if (o.tipo = "archivo")
                Mete(o)
    }
    static Completa() {                                     ; Tab: pasa la sugerencia al campo
        i := this.selI ? this.selI : this.sug.Length ? 1 : 0
        if !i
            return
        o := this.sug[i], t := o.t (o.tipo = "carpeta" ? "\" : "")
        this.eds["cmd"].Pon(t), this.Sugiere(), this.error := "", this.scr["lista"] := 0, this.Refresca()
    }
    static MueveSel(d) {
        n := this.sug.Length
        if !n
            return
        this.selI := this.selI = 0 ? (d > 0 ? 1 : n) : Max(1, Min(n, this.selI + d))
        if this.lim.Has("lista") {                          ; que el elegido quede a la vista
            L := this.lim["lista"], y := (this.selI - 1) * 46, s := this.scr.Get("lista", 0)
            this.scr["lista"] := y < s ? y : y + 46 > s + L.h ? y + 46 - L.h : s
        }
        this.Refresca()
    }

    ; ── Ventana ────────────────────────────────────────────────────────
    static Mensaje(tit, txt) => this.Pregunta(tit, txt, [["Aceptar", 0]])
    static Responde(i, *) {
        if !this.dlg
            return
        f := this.dlg.bot[i][2], this.dlg := 0, this.foco := ""
        if f
            f.Call()
        this.Refresca()
    }
    static Parte(t, w, tam) {                               ; corta un texto en renglones que entren en el ancho
        L := []
        loop parse t, "`n" {
            r := ""
            for p in StrSplit(A_LoopField, " ") {
                n := r (r = "" ? "" : " ") p
                if (Gfx.MideC(n, tam) <= w) {
                    r := n
                    continue
                }
                if (r != "")
                    L.Push(r)
                while (Gfx.MideC(p, tam) > w) {              ; rutas largas sin espacios
                    k := StrLen(p)
                    while (k > 1 && Gfx.MideC(SubStr(p, 1, k), tam) > w)
                        k--
                    L.Push(SubStr(p, 1, k)), p := SubStr(p, k + 1)
                }
                r := p
            }
            L.Push(r)
        }
        return L
    }
    static Mia(h) => h = this.hwnd
    ; El dibujo en memoria no necesita un DC de pantalla. Al abrir se prepara
    ; antes de hacer visible la ventana. WM_PAINT también usa esta misma rutina.
    static Renderiza(pw, ph) {
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            Gfx.Lienzo(pw, ph), this.escUsada := Gfx.esc, this.sucio := "todo"
        z := this.sucio, this.sucio := "", k := Gfx.esc
        if (z != "") {
            ah := A_TickCount, this.dt := Min(40, ah - this.tPrev), this.tPrev := ah, this.animando := this.sigue := false
            if z is Array {
                for q in z
                    this.Pinta(pw / k, ph / k, [q[1], q[2], q[3] - q[1], q[4] - q[2]])
            } else
                this.Pinta(pw / k, ph / k)
            for id, v in this.anim
                if (this.sobre == id ? v < 1 : true)
                    this.animando := true
            if this.sigue
                SetTimer(this.fCuadro, -10)
            else if this.animando
                SetTimer(this.fAnima, -10)
        }
        DllCall("gdiplus\GdipFlush", "ptr", Gfx.g, "int", 1)
        DllCall("GdiFlush")
    }
    static MPinta(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h)) {
            ; Conserva la última imagen real aunque Windows informe un tamaño de ícono.
            DllCall("ValidateRect", "ptr", h, "ptr", 0)
            return 0
        }
        if this.pintando {
            DllCall("ValidateRect", "ptr", h, "ptr", 0), this.repinta := true
            return 0
        }
        this.Medida(&pw, &ph)
        if (!Gfx.g || Gfx.w != pw || Gfx.h != ph || this.escUsada != Gfx.esc)
            this.sucio := "todo"
        if (this.sucio = "todo")
            DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0)
        this.pintando := true, this.repinta := false
        ps := Buffer(80, 0), dc := DllCall("BeginPaint", "ptr", h, "ptr", ps, "ptr")
        try {
            i := A_PtrSize + 4                              ; PAINTSTRUCT.rcPaint
            x := NumGet(ps, i, "int"), y := NumGet(ps, i + 4, "int")
            an := NumGet(ps, i + 8, "int") - x, al := NumGet(ps, i + 12, "int") - y
            if (dc && pw > 0 && ph > 0 && an > 0 && al > 0) {
                this.Renderiza(pw, ph)
                ; Una transición rápida puede interrumpir hasta un hilo crítico.
                this.Medida(&actualW, &actualH)
                if (actualW != pw || actualH != ph || this.escUsada != Gfx.esc)
                    this.repinta := true
                else if !this.minimizada {
                    de := Tema.falso ? Papel.Junta(x, y, an, al) : Gfx.hdc
                    DllCall("BitBlt", "ptr", dc, "int", x, "int", y, "int", an, "int", al, "ptr", de, "int", x, "int", y, "uint", 0xCC0020)
                    DllCall("GdiFlush")
                }
            }
        } finally {
            DllCall("EndPaint", "ptr", h, "ptr", ps)
            this.pintando := false
        }
        if (!this.minimizada && (this.repinta || this.sucio != ""))
            this.Refresca()
        return 0
    }
    static Medida(&w, &h) {
        r := Buffer(16, 0), DllCall("GetClientRect", "ptr", this.hwnd, "ptr", r)
        w := NumGet(r, 8, "int"), h := NumGet(r, 12, "int")
    }
    static Refresca() {
        if this.listo
            Rueda.Vence(), this.sucio := "todo", DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", 0, "int", 0)
    }
    static RefrescaIds(ids*) {                              ; redibuja solo los elementos indicados
        if (this.sucio = "todo")
            return
        z := this.sucio is Array ? this.sucio : [], k := Gfx.esc
        for id in ids {
            if !this.rects.Has(id)
                continue
            r := this.rects[id], n := [r[1] - 3, r[2] - 3, r[1] + r[3] + 3, r[2] + r[4] + 3], i := z.Length
            b := Buffer(16), NumPut("int", Floor(n[1] * k), "int", Floor(n[2] * k), "int", Ceil(n[3] * k), "int", Ceil(n[4] * k), b)
            DllCall("InvalidateRect", "ptr", this.hwnd, "ptr", b, "int", 0)
            while i > 0 {                                   ; junta las zonas que se tocan; las lejanas van por separado
                q := z[i], u := [Min(n[1], q[1]), Min(n[2], q[2]), Max(n[3], q[3]), Max(n[4], q[4])]
                if (z.Length > 4 || (u[3] - u[1]) * (u[4] - u[2]) <= 1.25 * ((n[3] - n[1]) * (n[4] - n[2]) + (q[3] - q[1]) * (q[4] - q[2])))
                    n := u, z.RemoveAt(i), i := z.Length
                else
                    i--
            }
            z.Push(n)
        }
        if z.Length
            this.sucio := z
    }
    static Anima() => this.RefrescaIds(this.sobre, this.anim*)
    static MCalcula(w, l, m, h) {
        if this.Mia(h)
            return 0                                        ; todo el rectángulo es cliente
    }
    static XY(l) => [(l << 48 >> 48) / Gfx.esc, (l << 32 >> 48) / Gfx.esc]
    static XYp(l) {
        b := Buffer(8), NumPut("int", l << 48 >> 48, "int", l << 32 >> 48, b)
        DllCall("ScreenToClient", "ptr", this.hwnd, "ptr", b)
        return [NumGet(b, 0, "int") / Gfx.esc, NumGet(b, 4, "int") / Gfx.esc]
    }
    static MActivaNC(w, l, m, h) {                          ; el material no se apaga al perder el foco
        if !this.Mia(h)
            return
        ; Al recuperar el foco, Windows aprovecha este aviso para dibujar su barra de título
        ; clásica encima. Se responde con la ventana "oculta" para él, así no dibuja nada.
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", 0x86, "ptr", 1, "ptr", -1, "ptr")
        if (e & 0x10000000)
            DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MSinMarco(w, l, m, h) {
        if this.Mia(h)
            return 0
    }
    static MZona(w, l, m, h) {                              ; se arrastra desde el título; el tamaño es fijo
        if !this.Mia(h)
            return
        p := this.XYp(l), q := this.Busca(p[1], p[2])
        return p[2] < 42 && !q ? 2 : 1
    }
    static MActiva(w, l, m, h) {
        if !this.Mia(h)
            return
        this.activa := (w & 0xFFFF) != 0
        if !this.activa
            this.pop := 0
        this.Refresca()
    }
    static MTam(w, l, m, h) {
        if !this.Mia(h)
            return
        if (w = 1) {                                        ; SIZE_MINIMIZED
            this.minimizada := true, this.copiaCompleta := false
            return
        }
        if (w != 0 && w != 2)
            return
        transicion := this.minimizada
        this.minimizada := false
        this.Refresca()
        if (transicion && !this.abriendo && !this.pintando && DllCall("IsWindowVisible", "ptr", h))
            this.PresentaYa()
    }
    static MDpi(w, l, m, h) {
        if !this.Mia(h)
            return
        this.dpi := w & 0xFFFF, Gfx.esc := this.dpi / 96 * this.escala / 100
        DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", x := NumGet(l, 0, "int"), "int", y := NumGet(l, 4, "int"), "int", NumGet(l, 8, "int") - x, "int", NumGet(l, 12, "int") - y, "uint", 0x14)
        return 0
    }
    static MCambio(w, l, m, h) {
        if (this.Mia(h) && w = 0x14)                        ; cambió el fondo de pantalla
            Papel.clave := "", SetTimer(this.fCuadro, -1500)
        if (this.Mia(h) && (Tema.modo = "Sistema" || Tema.acento = "Sistema"))
            SetTimer(ObjBindMethod(this, "AplicaTema"), -300)
    }
    static temaPend := false
    static AplicaTema() {
        if !this.visible {                                  ; escondida: si se le pone el acrílico ahora, Windows 11 dibuja
            this.temaPend := true                           ; el vidrio igual, vacío y sin poder tocarlo. Se aplica al mostrarla
            return
        }
        this.temaPend := false, Tema.Aplica(this.hwnd), this.Refresca()
    }
    static MCursor(w, l, m, h) {
        if (!this.Mia(h) || w != h || (l & 0xFFFF) != 1)
            return
        DllCall("SetCursor", "ptr", DllCall("LoadCursor", "ptr", 0, "ptr", this.cursorI ? 32513 : 32512, "ptr"))
        return 1
    }
    static ayudas := Map("b.ajus", "Ajustes (Ctrl+,)", "w.cerrar", "Cerrar (Esc)", "b.exa", "Elegir un archivo", "b.adm", "Ctrl+Mayús+Enter"), gAy := 0
    static sueltos := 0                                     ; movimientos seguidos con el botón suelto (ver MMueve)
    static Ayuda(ver := 1) {                                ; cartelito con el nombre del botón
        if this.gAy
            this.gAy.Destroy(), this.gAy := 0
        id := this.sobre
        if (!ver || !this.ayudas.Has(id) || !this.rects.Has(id) || this.pop || this.dlg || !this.activa || this.presion != "")
            return
        P := Tema.P, k := Gfx.esc, r := this.rects[id], t := this.ayudas[id], w := Round((Gfx.Mide(t, 12.5) + 24) * k), h := Round(30 * k)
        g := this.gAy := Gui("-Caption +ToolWindow +E0x08000020 -DPIScale +Owner" this.hwnd), g.BackColor := Format("{:06X}", P.tarjeta & 0xFFFFFF), g.MarginX := g.MarginY := 0
        dc := DllCall("GetDC", "ptr", 0, "ptr"), sis := DllCall("GetDeviceCaps", "ptr", dc, "int", 90), DllCall("ReleaseDC", "ptr", 0, "ptr", dc)
        g.SetFont("s" Round(12.5 * k * 72 / sis, 1) " c" (P.oscuro ? "F2F2F2" : "1B1B1B"), "Segoe UI"), g.Add("Text", "x0 y0 w" w " h" h " Center 0x200", t)
        b := Buffer(8), NumPut("int", Round((r[1] + r[3] / 2) * k) - w // 2, "int", Round(r[2] > 300 ? (r[2] - 38) * k : (r[2] + r[4] + 6) * k), b), DllCall("ClientToScreen", "ptr", this.hwnd, "ptr", b)
        Tema.Dwm(g.Hwnd, 33, 3), Tema.Dwm(g.Hwnd, 20, P.oscuro), g.Show("NA x" Max(0, NumGet(b, 0, "int")) " y" NumGet(b, 4, "int") " w" w " h" h)
    }
    static Busca(x, y) {
        i := this.hits.Length
        while i > 0 {
            q := this.hits[i--]
            if (x >= q.x && x < q.x + q.w && y >= q.y && y < q.y + q.h)
                return q
        }
        return 0
    }
    static MMueve(w, l, m, h) {
        if !this.Mia(h) {
            if (this.sobre != "" && !this.arrastre)
                this.PonSobre(0)
            return
        }
        Critical
        p := this.XY(l), this.mx := p[1], this.my := p[2]
        ; se soltó el botón y el aviso no llegó: lo corta, pero solo si dos movimientos seguidos lo ven suelto
        ; (justo al apretar, Windows a veces todavía no lo cuenta como apretado)
        this.sueltos := this.arrastre && !Gfx.BotonAbajo() ? this.sueltos + 1 : 0
        if (this.sueltos >= 2) {
            this.arrastre := 0, this.presion := "", this.sueltos := 0, DllCall("ReleaseCapture"), this.Refresca()
            return 0
        }
        if this.sueltos                                     ; la primera vez solo espera: no mueve nada
            return 0
        if this.arrastre {
            this.arrastre.Call(p[1], p[2])
            if !(this.presion = "barra.ajus" && Rueda.Muestra("ajus"))
                this.Refresca()
            return 0
        }
        t := Buffer(24, 0), NumPut("uint", 24, "uint", 2, "ptr", h, t), DllCall("TrackMouseEvent", "ptr", t)
        this.PonSobre(this.Busca(p[1], p[2]))
        return 0
    }
    static PonSobre(q) {
        id := q ? q.id : "", this.cursorI := q && q.texto
        if (id != this.sobre)
            this.Ayuda(0), SetTimer(this.fAyuda, this.ayudas.Has(id) ? -600 : 0), ant := this.sobre, this.sobre := id, this.RefrescaIds(ant, id)
    }
    static MSale(w, l, m, h) {
        if !this.Mia(h)
            return
        if !this.arrastre
            this.PonSobre(0)
        if (m = 0x2A2)                                      ; al salir del botón, Windows repintaba el marco clásico
            return 0
    }
    ; Con la barra de título siempre puesta, cambiar el título o el ícono hace que Windows
    ; repinte su marco clásico encima de la ventana. Se hace con la ventana "oculta" para él.
    static MSinRepinte(w, l, m, h) {
        if (!this.Mia(h) || !DllCall("IsWindowVisible", "ptr", h))
            return
        e := DllCall("GetWindowLongPtrW", "ptr", h, "int", -16, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e & ~0x10000000)
        r := DllCall("DefWindowProcW", "ptr", h, "uint", m, "ptr", w, "ptr", l, "ptr")
        DllCall("SetWindowLongPtrW", "ptr", h, "int", -16, "ptr", e)
        return r
    }
    static MBaja(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        this.Ayuda(0), p := this.XY(l), q := this.Busca(p[1], p[2]), DllCall("SetCapture", "ptr", h)
        this.presion := q ? q.id : ""
        if (!this.dlg && !(q && this.eds.Has(q.id)))
            this.foco := this.vista = "edit" ? "cmd" : "", this.Refresca()
        if (q && q.baja)
            q.baja.Call(p[1], p[2], m = 0x203), this.Refresca()
        else if q
            this.RefrescaIds(q.id)
        return 0
    }
    static MSube(w, l, m, h) {
        if !this.Mia(h)
            return
        Critical
        p := this.XY(l), q := this.Busca(p[1], p[2]), id := this.presion
        this.presion := "", this.arrastre := 0
        DllCall("ReleaseCapture"), Critical("Off")
        if (q && q.id = id && q.fn && (SubStr(id, 1, 3) = "dlg" || id = "w.cerrar"))
            SetTimer(q.fn, -1)                              ; fuera del mensaje del mouse: puede abrir un cuadro de Windows o cerrar el programa
        else if (q && q.id = id && q.fn)
            q.fn.Call()
        this.Refresca()
        return 0
    }
    static MSuelta(w, l, m, h) {
        if this.Mia(h)
            this.arrastre := 0, this.presion := ""
    }
    static MDer(w, l, m, h) {
        if !this.Mia(h)
            return
        p := this.XY(l), this.mx := p[1], this.my := p[2], q := this.Busca(p[1], p[2])
        if (q && q.der)
            q.der.Call(), this.Refresca()
        return 0
    }
    static MRueda(w, l, m, h) {
        Critical
        d := (w << 32 >> 48) / 120, p := this.XYp(l), k := ""
        for id, q in this.lim
            if (q.max > 0 && p[1] >= q.x && p[1] < q.x + q.w && p[2] >= q.y && p[2] < q.y + q.h && (!this.pop || id = "pop") && !this.dlg)
                k := id
        if (k != "")
            Rueda.Gira(k, -d * 90)
        return 0
    }
    static MSistema(w, l, m, h) {
        if !this.Mia(h)
            return
        k := w & 0xFFF0, n := k = 0xF020 ? 6 : k = 0xF030 ? 3 : k = 0xF120 ? 9 : 0
        if n {
            this.Estado(n)
            return 0
        }
    }
    static Late() {
        if (!this.activa || this.foco = "" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        this.parpadeo := !this.parpadeo, this.RefrescaIds(this.foco)
    }
    static MMovida(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso)
            return
        b := Buffer(8, 0), DllCall("ClientToScreen", "ptr", h, "ptr", b), k := this.previo, this.previo := ""
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {      ; ya lo armó Adelanta antes de moverse
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (Papel.Vivo() && Gfx.g && !this.pintando && this.sucio = "" && Papel.lista == Papel.Llave(h)) {
            ; vidrio en vivo: mientras se arrastra, Windows no deja correr los temporizadores ni siempre redibuja,
            ; así que en cada movimiento se copia lo de atrás y se dibuja acá mismo
            Critical
            Papel.Junta(0, 0, Gfx.w, Gfx.h, NumGet(b, 0, "int"), NumGet(b, 4, "int"))
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        if (k == NumGet(b, 0, "int") "|" NumGet(b, 4, "int") && Papel.lista == Papel.Llave(h)) {
            dc := DllCall("GetDCEx", "ptr", h, "ptr", 0, "uint", 0xA, "ptr")
            DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", Gfx.w, "int", Gfx.h, "ptr", Papel.jdc, "int", 0, "int", 0, "uint", 0xCC0020)
            DllCall("ReleaseDC", "ptr", h, "ptr", dc), DllCall("GdiFlush")
            return
        }
        DllCall("InvalidateRect", "ptr", h, "ptr", 0, "int", 0), DllCall("UpdateWindow", "ptr", h)
    }
    static Adelanta(x, y) {
        this.previo := "", this.Medida(&pw, &ph)
        WinGetPos(&vx, &vy, , , this.hwnd)
        if (vx = x && vy = y || !Gfx.g || Gfx.w != pw || Gfx.h != ph || this.sucio = "todo" || DllCall("IsIconic", "ptr", this.hwnd))
            return
        Papel.Junta(0, 0, pw, ph, x, y), this.previo := x "|" y
        if GetKeyState("LButton", "P")                      ; arrastrando: espera al comienzo de un cuadro, así el movimiento y el fondo salen juntos
            try DllCall("dwmapi\DwmFlush")
    }
    static MUbica(w, l, m, h) {
        if (!this.Mia(h) || !Tema.falso || !Gfx.g || this.abriendo || this.minimizada)
            return
        i := 2 * A_PtrSize                                  ; WINDOWPOS.x
        if !(NumGet(l, i + 16, "uint") & 2)
            this.Adelanta(NumGet(l, i, "int"), NumGet(l, i + 4, "int"))
    }
    ; Conservar WS_CAPTION permite pedir las animaciones de Windows. El marco
    ; queda a cargo de MCalcula y MZona durante toda la vida de la ventana.
    static abriendo := false, minimizada := false, copiaCompleta := false
    static AlternaAnim() {
        this.animV := !this.animV
        Tema.Dwm(this.hwnd, 3, !this.animV)
    }
    static Presenta(maximizada := false) {
        h := this.hwnd, antes := A_IsCritical
        Critical
        this.abriendo := true, this.copiaCompleta := false
        try {
            Tema.Dwm(h, 3, 1), this.Cubre(true)
            this.Medida(&pw, &ph)
            if (!maximizada && pw > 0 && ph > 0 && !this.pintando) {
                this.pintando := true, this.sucio := "todo"
                try
                    this.Renderiza(pw, ph)
                finally
                    this.pintando := false
            }
            if maximizada {
                ; Conservar el rectángulo normal para restaurar. Dibujar ya al
                ; tamaño final del área de trabajo mientras sigue cubierta.
                DllCall("ShowWindow", "ptr", h, "int", 3)
                if (!DllCall("IsZoomed", "ptr", h) && !DllCall("IsIconic", "ptr", h))
                    DllCall("ShowWindow", "ptr", h, "int", 3)
            } else {
                ; SWP_SHOWWINDOW | NOZORDER | NOMOVE | NOSIZE: se activa todavía tapada,
                ; así Windows no recalcula el marco (borde blanco) después de destaparla.
                ; El primer cuadro se copia antes de entregar el foco.
                if !DllCall("SetWindowPos", "ptr", h, "ptr", 0, "int", 0, "int", 0, "int", 0, "int", 0, "uint", 0x47)
                    DllCall("ShowWindow", "ptr", h, "int", 5)
            }
            this.PresentaYa()
            try DllCall("dwmapi\DwmFlush")
        } finally {
            this.abriendo := false
            this.Cubre(false), Tema.Dwm(h, 3, !this.animV)
            Critical(antes)
        }
    }
    static PresentaYa() {
        ; RDW_INVALIDATE | RDW_NOERASE | RDW_UPDATENOW | RDW_ALLCHILDREN
        DllCall("RedrawWindow", "ptr", this.hwnd, "ptr", 0, "ptr", 0, "uint", 0x1A1)
        DllCall("GdiFlush")
    }
    static MBorra(w, l, m, h) {
        if !this.Mia(h)
            return
        ; A veces WM_ERASEBKGND se adelanta a WM_WINDOWPOSCHANGED. El DC
        ; pertenece a Windows y puede cubrir solo una parte del cliente.
        if (w && (this.abriendo || this.minimizada))
            this.CopiaPrevia(h, w)
        return 1
    }
    static MPosCambiada(w, l, m, h) {
        if !this.Mia(h)
            return
        if DllCall("IsIconic", "ptr", h)
            this.minimizada := true, this.copiaCompleta := false
        else if (this.minimizada || this.abriendo)
            this.CopiaPrevia(h)
        ; Sin valor entero para que DefWindowProc envíe WM_SIZE y WM_MOVE.
    }
    static CopiaPrevia(h, prestado := 0) {
        if (this.copiaCompleta || this.pintando || !Gfx.g || Tema.falso || this.escUsada != Gfx.esc)
            return false
        if (DllCall("IsIconic", "ptr", h) || !DllCall("IsWindowVisible", "ptr", h))
            return false
        this.Medida(&pw, &ph)
        if (Gfx.w != pw || Gfx.h != ph)
            return false
        dc := prestado ? prestado : DllCall("GetDC", "ptr", h, "ptr")
        if !dc
            return false
        try {
            r := Buffer(16, 0)
            tipo := DllCall("GetClipBox", "ptr", dc, "ptr", r)
            if (tipo < 2)
                return false
            if !DllCall("BitBlt", "ptr", dc, "int", 0, "int", 0, "int", pw, "int", ph, "ptr", Gfx.hdc, "int", 0, "int", 0, "uint", 0xCC0020)
                return false
            DllCall("GdiFlush")
            this.copiaCompleta := tipo = 2 && !NumGet(r, 0, "int64") && NumGet(r, 8, "int") = pw && NumGet(r, 12, "int") = ph
            return true
        } finally {
            if !prestado
                DllCall("ReleaseDC", "ptr", h, "ptr", dc)
        }
    }
    static Estado(n) {                                      ; 6 minimizar · 3 maximizar · 9 restaurar
        this.pop := 0
        DllCall("ShowWindow", "ptr", this.hwnd, "int", n)
        if (n != 6)
            this.Refresca()
    }

    ; ── Teclado ────────────────────────────────────────────────────────
    static MTecla(vk, l, m, h) {
        if !this.Mia(h)
            return
        c := GetKeyState("Ctrl", "P") || GetKeyState("Ctrl"), a := GetKeyState("Alt", "P") || GetKeyState("Alt"), s := GetKeyState("Shift", "P") || GetKeyState("Shift")
        if this.Tecla(vk, c, a, s, l & 0x40000000 != 0)
            return 0
    }
    static Tecla(vk, c, a, s, rep := false) {
        if (this.dlg || this.pop)
            return this.TeclaMenu(vk, c, a, s)
        if (vk = 0x1B) {
            if (this.vista != "edit")
                this.vista := "edit", this.foco := "cmd", this.Refresca()
            else
                this.Oculta()
            return true
        }
        if (c && !a && vk = 0xBC)
            return (this.Ajustes(), true)
        if (c && !a && vk = 0x57)
            return (this.Oculta(), true)
        if (this.vista != "edit")
            return false
        this.foco := "cmd"
        switch vk {
            case 0x0D: SetTimer(this.Ejecuta.Bind(this, c && s), -1)       ; fuera del mensaje: puede abrir un cuadro de Windows
            case 0x26: this.MueveSel(-1)
            case 0x28: this.MueveSel(1)
            case 0x21: this.MueveSel(-5)
            case 0x22: this.MueveSel(5)
            case 0x09: this.Completa()
            case 0x2E:
                if (s && this.selI && this.sug[this.selI].tipo = "hist")
                    this.Olvida(this.sug[this.selI].t)
                else
                    return this.TeclaCampo(vk, c && !a, s)
            default: return this.TeclaCampo(vk, c && !a, s)
        }
        return true
    }
    static MLetra(w, l, m, h) {
        if !this.Mia(h)
            return
        if (this.foco = "" || w < 32 || w = 127 || !this.eds.Has(this.foco) || this.pop)
            return 0
        this.eds[this.foco].Mete(Chr(w)), this.CambioCampo()
        return 0
    }
    static CambioCampo() {
        this.parpadeo := true
        if (this.foco = "cmd")
            this.error := "", this.scr["lista"] := 0, this.Sugiere()
        this.Refresca()
    }
    static TeclaCampo(vk, c, s) {
        e := this.eds[this.foco], n := StrLen(e.t)
        switch vk {
            case 0x25: e.Mueve(e.a != e.c && !s ? Min(e.a, e.c) : c ? this.Palabra(e, -1) : e.c - 1, s)
            case 0x27: e.Mueve(e.a != e.c && !s ? Max(e.a, e.c) : c ? this.Palabra(e, 1) : e.c + 1, s)
            case 0x24: e.Mueve(0, s)
            case 0x23: e.Mueve(n, s)
            case 0x08, 0x2E:
                if (c && e.a = e.c)
                    e.a := this.Palabra(e, vk = 0x08 ? -1 : 1)
                vk = 0x08 ? e.Atras() : e.Supr()
                return (this.CambioCampo(), true)
            case 0x0D:
                if this.dlg
                    return (this.Responde(1), true)
                return false
            default:
                if !c
                    return false
                switch vk {
                    case 0x41: e.a := 0, e.c := n
                    case 0x43, 0x58:
                        if (e.a != e.c) {
                            A_Clipboard := e.Sel
                            if (vk = 0x58)
                                e.Guarda(), e.Quita(), this.CambioCampo()
                        }
                    case 0x56:
                        x := RegExReplace(A_Clipboard, "[\r\n\t]+", " "), e.Mete(SubStr(x, 1, 2000)), this.CambioCampo()
                    case 0x5A: e.Deshace(), this.CambioCampo()
                }
        }
        this.parpadeo := true, this.Refresca()
        return true
    }
    static Palabra(e, d) {
        if (d < 0)
            return RegExMatch(Sano(SubStr(e.t, 1, e.c)), "\S+\s*$", &g) ? g.Pos - 1 : 0
        return RegExMatch(e.t, "\S+\s*", &g, e.c + 1) ? g.Pos + g.Len - 1 : StrLen(e.t)
    }
    static TeclaMenu(vk, c, a, s) {
        if (q := this.pop) {
            n := q.items.Length
            switch vk {
                case 0x1B: this.pop := 0
                case 0x26, 0x28:
                    i := q.cur, d := vk = 0x26 ? -1 : 1
                    loop n {
                        i := i = 0 && d < 0 ? n : Mod(i - 1 + d + n, n) + 1
                        if this.Vale(q.items[i])
                            break
                    }
                    q.cur := i, this.PopVe()
                case 0x0D, 0x20:
                    if (q.cur && this.Vale(q.items[q.cur]))
                        this.PopElige(q.cur)
            }
            this.Refresca()
            return true
        }
        q := this.dlg
        if (vk = 0x09 && q.campos.Length > 1) {
            for x in q.campos
                if (x[1] = q.campo) {
                    q.campo := q.campos[Mod(A_Index, q.campos.Length) + 1][1]
                    break
                }
            e := this.eds[q.campo], e.a := 0, e.c := StrLen(e.t), this.foco := q.campo, this.Refresca()
            return true
        }
        if (vk = 0x1B)
            return (this.Responde(q.bot.Length), true)      ; Esc es siempre el último botón: cancelar
        if (q.campo != "") {
            for x in q.campos                               ; se eligió otro campo con el mouse
                if (x[1] = this.foco)
                    q.campo := x[1]
            this.foco := q.campo
        }
        if (q.campo != "" && vk != 0x09 && vk != 0x0D)
            return this.TeclaCampo(vk, c && !a, s)
        switch vk {
            case 0x0D, 0x20: this.Responde(q.cur)
            case 0x09, 0x27, 0x25: q.cur := Mod(q.cur - 1 + (vk = 0x25 || vk = 0x09 && s ? q.bot.Length - 1 : 1), q.bot.Length) + 1, this.Refresca()
        }
        return !(a && !c)
    }

    ; ── Menús y piezas ─────────────────────────────────────────────────
    static I(t, k, fn, on := 0, si := true) => {t: t, k: k, fn: fn, on: on, si: si}
    static Ajustes(*) {
        this.pop := 0, this.vista := this.vista = "ajus" ? "edit" : "ajus", this.foco := this.vista = "edit" ? "cmd" : "", this.Refresca()
    }
    static Vale(q) => q is Object ? q.si : q != "-"
    static Alto(q) => q is Object ? (q.HasOwnProp("al") ? q.al : 32) : q != "-" ? 32 : 9
    static Menu(id, x, y, L, w := 0, cur := 0, arriba := false) {
        this.Medida(&pw, &ph), H1 := ph / Gfx.esc, W1 := pw / Gfx.esc, an := w, al := 8
        for q in L {
            al += this.Alto(q)
            if q is Object
                an := Max(an, Gfx.Mide(q.t, 13) + (q.k = "" ? 0 : Gfx.Mide(q.k, 12) + 30) + 58)
            else
                an := Max(an, Gfx.Mide(q, 14) + 58)
        }
        an := Min(an, W1 - 16), tot := al, al := Min(al, H1 - 60)
        if arriba
            y := Max(44, y - al)
        else if (y + al > H1 - 8)
            y := id = "ctx" && y - al >= 44 ? y - al : Max(44, H1 - 8 - al)
        this.scr["pop"] := 0, this.lim["pop"] := {x: 0, y: 0, w: 0, h: 0, max: Max(0, tot - al)}
        this.pop := {id: id, x: Max(8, Min(x, W1 - an - 8)), y: y, w: an, h: al, items: L, cur: cur, tot: tot}, this.PopVe()
    }
    static PopAbre(id, x, y, w, h, items, act, fn, *) {
        L := []
        for t in items
            L.Push(this.I(t, "", this.EligeFn(fn, A_Index), A_Index = act))
        this.Medida(&pw, &ph), al := items.Length * 32 + 8, H1 := ph / Gfx.esc
        this.Menu(id, x, y + h + 4 + al > H1 - 8 ? Max(44, y - al - 4) : y + h + 4, L, w, act)
    }
    static EligeFn(fn, i) => () => fn.Call(i)
    static PopVe() {                                        ; mantiene visible la opción marcada
        q := this.pop, y := 0
        if !q.cur
            return
        loop q.cur - 1
            y += this.Alto(q.items[A_Index])
        s := this.scr.Get("pop", 0)
        this.scr["pop"] := Max(0, Min(this.lim["pop"].max, y < s ? y : y + 40 > s + q.h ? y + 40 - q.h : s))
    }
    static PopElige(i) {
        f := this.pop.items[i].fn, this.pop := 0, SetTimer(() => (f.Call(), this.Refresca()), -1)
    }
    static PintaPop(W, H) {
        P := Tema.P, q := this.pop
        this.Hit("pop.fondo", 0, 0, W, H, 0, (*) => this.pop := 0, , (*) => this.pop := 0)
        this.Sombra(q.x, q.y, q.w, q.h)
        this.Hit("pop.caja", q.x, q.y, q.w, q.h)
        s := this.scr.Get("pop", 0), this.lim["pop"] := {x: q.x, y: q.y, w: q.w, h: q.h, max: Max(0, q.tot - q.h)}
        this.Clip(q.x, q.y + 1, q.w, q.h - 2), y := q.y + 4 - s
        for t in q.items {
            al := this.Alto(t)
            if (al = 9)
                Gfx.Linea(q.x + 10, y + 4.5, q.x + q.w - 10, y + 4.5, P.divisor)
            else if (y < q.y + q.h && y + al > q.y) {
                if t.si
                    this.Fondo("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, 5, A_Index = q.cur ? P.sel : 0)
                aw := t.k = "" ? 0 : Gfx.Mide(t.k, 12)
                Gfx.Texto(t.t, q.x + 14, y, q.w - 46 - aw, al - 1, t.HasOwnProp("tam") ? t.tam : 13, t.si ? P.texto : P.texto3 & 0xFFFFFF | 0x55000000, 0, "n", true)
                if aw
                    Gfx.Texto(t.k, q.x + q.w - 14 - aw - (t.on ? 22 : 0), y, aw + 4, al - 1, 12, P.texto3)
                if t.on
                    Gfx.Icono("ok", q.x + q.w - 31, y + (al - 16) / 2, 15, P.acento, 1.6)
                if t.si
                    this.Hit("pop." A_Index, q.x + 4, y, q.w - 8, al - 1, ObjBindMethod(this, "PopElige", A_Index))
            }
            y += al
        }
        this.ClipFin(), this.Barra("pop")
    }
    static Sombra(x, y, w, h) {
        loop 5
            Gfx.Caja(x - A_Index, y - A_Index + 3, w + A_Index * 2, h + A_Index * 2, 8 + A_Index, 0x0C000000)
        Gfx.Caja(x, y, w, h, 8, Tema.P.tarjeta), Gfx.Borde(x, y, w, h, 8, Tema.P.borde)
    }
    static PintaDlg(W, H) {
        P := Tema.P, q := this.dlg, an := Min(440, W - 40), L := q.txt = "" ? [] : this.Parte(Lengua.Lineas(q.txt), an - 48, 13.5)   ; se traduce entero y después se corta
        Gfx.Caja(0, 0, W, H, 0, P.oscuro ? 0x78000000 : 0x40000000), this.Hit("dlg.fondo", 0, 0, W, H)
        al := 128 + L.Length * 20 + (L.Length && q.campos.Length ? 14 : 0), x := (W - an) / 2
        for c in q.campos
            al += c[2] = "" ? 46 : 70
        y := Max(20, (H - al) / 2 - 20)
        this.Sombra(x, y, an, al)
        Gfx.Texto(q.tit, x + 24, y + 18, an - 48, 30, 18, P.texto, 0, "s"), yy := y + 58
        for t in L
            Gfx.TextoC(t, x + 24, yy, an - 44, 20, 13.5, P.texto2), yy += 20
        if (L.Length && q.campos.Length)                    ; aire entre la explicación y el primer campo
            yy += 14
        for c in q.campos {
            if (c[2] != "")
                Gfx.Texto(c[2], x + 24, yy - 4, an - 48, 22, 13.5, P.texto2), yy += 24
            this.Campo(c[1], x + 24, yy, an - 48, 36), yy += 46
        }
        n := q.bot.Length, bw := n = 1 ? 130 : (an - 48 - (n - 1) * 8) / n, bx := n = 1 ? x + an - 154 : x + 24
        for b in q.bot {
            id := "dlg" A_Index, pr := A_Index = 1
            this.Fondo(id, bx, y + al - 54, bw, 34, 6, pr ? P.acento : P.num)
            Gfx.Borde(bx, y + al - 54, bw, 34, 6, A_Index = q.cur && q.campo = "" ? P.texto : P.borde, A_Index = q.cur && q.campo = "" ? 1.6 : 1)
            Gfx.Texto(b[1], bx, y + al - 55, bw, 34, 13.5, pr ? P.enAcento : P.texto, 1, pr ? "s" : "n")
            this.Hit(id, bx, y + al - 54, bw, 34, ObjBindMethod(this, "Responde", A_Index)), bx += bw + 8
        }
    }
    static Siempre() {
        this.fijada := !this.fijada, WinSetAlwaysOnTop(this.fijada, this.hwnd)
        this.Aviso(this.fijada ? "Siempre visible: activado" : "Siempre visible: desactivado")
    }
    static Aviso(t) {
        this.avisoT := t, SetTimer(this.fAviso, StrLen(t) > 60 ? -5500 : -3200), this.Refresca()
    }
    static FinAviso() {
        this.avisoT := "", this.Refresca()
    }
    static Hit(id, x, y, w, h, fn := 0, baja := 0, texto := false, der := 0) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := x2 - x, h := y2 - y
            if (w <= 0 || h <= 0)
                return
        }
        this.hitsN.Push({id: id, x: x, y: y, w: w, h: h, fn: fn, baja: baja, texto: texto, der: der})
    }
    static Clip(x, y, w, h) {
        if this.clips.Length {
            c := this.clips[-1], x2 := Min(x + w, c[1] + c[3]), y2 := Min(y + h, c[2] + c[4])
            x := Max(x, c[1]), y := Max(y, c[2]), w := Max(0, x2 - x), h := Max(0, y2 - y)
        }
        this.clips.Push([x, y, w, h]), Gfx.Recorte(x, y, w, h)
    }
    static ClipFin() {
        if this.clips.Length
            this.clips.Pop()
        if this.clips.Length
            Gfx.Recorte(this.clips[-1]*)
        else
            Gfx.SinRecorte()
    }
    static Brillo(id) {                                     ; 0..1, transición suave al pasar el mouse
        obj := this.sobre == id, v := this.anim.Get(id, 0)
        if (obj && v < 1)
            v := Min(1, v + (this.animV ? this.dt / 90 : 1)), this.animando := true
        else if (!obj && v > 0)
            v := Max(0, v - (this.animV ? this.dt / 160 : 1)), this.animando := true
        if v
            this.anim[id] := v
        else if this.anim.Has(id)
            this.anim.Delete(id)
        return v
    }
    static Fondo(id, x, y, w, h, r, base := 0) {
        P := Tema.P
        if Gfx.Fuera(x, y, w, h)
            return
        if base
            Gfx.Caja(x, y, w, h, r, base)
        if (this.presion == id && this.sobre == id)
            Gfx.Caja(x, y, w, h, r, P.aprieta)
        else if (v := this.Brillo(id))
            Gfx.Caja(x, y, w, h, r, (Round((P.sobre >> 24) * v) << 24) | (P.sobre & 0xFFFFFF))
    }
    static BIcono(id, x, y, w, h, ic, fn, on := false, tam := 16, r := 6) {
        this.Fondo(id, x, y, w, h, r, on ? Tema.P.sel : 0)
        Gfx.Icono(ic, x + (w - tam) / 2, y + (h - tam) / 2, tam, on ? Tema.P.acento : Tema.P.texto2, 1.35)
        this.Hit(id, x, y, w, h, fn)
    }
    static Campo(id, x, y, w, h, mono := false, mal := false) {
        P := Tema.P, e := this.eds[id], f := this.foco = id
        this.Fondo(id, x, y, w, h, 6, P.campo)
        Gfx.Borde(x, y, w, h, 6, mal ? P.peligro : f ? P.acento : P.borde, f || mal ? 1.4 : 1)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "CampoBaja", id), true)
        e.Dibuja(x + 11, y, w - 22, h, 15, mono ? "m" : "n", P.texto, false, f)
    }
    static CampoBaja(id, x, y, doble) {
        e := this.eds[id], this.foco := id, this.parpadeo := true
        this.TomaTexto(e, x, doble)
    }
    static TomaTexto(e, x, doble) {
        if doble
            e.a := 0, e.c := StrLen(e.t)
        else
            e.c := e.a := e.PosDe(x), this.arrastre := (mx, my) => e.c := e.PosDe(mx)
    }
    static Combo(id, x, y, w, h, items, act, fn) {          ; lista desplegable
        P := Tema.P, ab := this.pop && this.pop.id = id
        this.Fondo(id, x, y, w, h, 6, P.num), Gfx.Borde(x, y, w, h, 6, ab ? P.texto3 : P.borde)
        Gfx.Texto(act ? items[act] : "", x + 11, y, w - 38, h, 14, P.texto, 0, "n", true)
        Gfx.Icono("combo", x + w - 27, y + (h - 15) / 2, 15, P.texto2, 1.3)
        this.Hit(id, x, y, w, h, 0, ObjBindMethod(this, "PopAbre", id, x, y, w, h, items, act, fn))
    }
    static Barra(k) {                                       ; barra de desplazamiento fina
        r := this.lim[k]
        if (r.max <= 0)
            return
        al := Max(24, r.h * r.h / (r.h + r.max)), y := r.y + 3 + (r.h - 6 - al) * this.scr.Get(k, 0) / r.max
        id := "barra." k, an := this.presion = id || this.sobre = id ? 6 : 3
        Gfx.Caja(r.x + r.w - 4 - an, y, an, al, an / 2, Tema.P.texto3)
        this.Hit(id, r.x + r.w - 14, r.y, 14, r.h, 0, ObjBindMethod(this, "BarraBaja", k, al))
    }
    static BarraBaja(k, al, x, y, doble) {                  ; arrastrar la barra con el mouse
        r := this.lim[k], util := r.h - 6 - al, y0 := r.y + 3 + util * this.scr.Get(k, 0) / r.max
        d := y >= y0 && y <= y0 + al ? y - y0 : al / 2
        mv(mx, my) {
            this.scr[k] := Max(0, Min(r.max, (my - d - r.y - 3) / Max(1, util) * r.max))
        }
        mv(x, y), this.arrastre := mv
    }
    static AbreZona(k, x, y, w, h) {
        this.zona := {x: x, y: y, w: w, h: h}, this.Clip(x, y, w, h)
        mx := this.limV.Has(k) ? this.limV[k].max : 0
        this.scr[k] := Max(0, Min(this.scr.Get(k, 0), mx))
        return y - this.scr[k] + 0.002                      ; así lo que cae justo entre dos píxeles redondea siempre para el mismo lado
    }
    static CierraZona(k, yFin) {
        z := this.zona, tot := Round(yFin - (z.y - this.scr[k]) - 0.002, 3)
        this.ClipFin()
        this.lim[k] := {x: z.x, y: z.y, w: z.w, h: z.h, max: Max(0, tot - z.h), s0: this.scr[k]}
        this.Barra(k)
        if (this.scr[k] > this.lim[k].max)
            this.sigue := true
    }
    static Titulo(t, sub, x, y) {
        Gfx.Texto(t, x, y + 16, 500, 32, 22, Tema.P.texto, 0, "s")
        Gfx.Texto(sub, x, y + 48, 900, 20, 13, Tema.P.texto3)
        return y + 78
    }
    static Ind(L, v, no := 1) {
        for q in L
            if (q = v)
                return A_Index
        return no
    }
    static Llave(id, x, y, on, fn) {
        P := Tema.P
        this.Fondo(id, x, y, 42, 22, 11, on ? P.acento : P.campo)
        if !on
            Gfx.Borde(x, y, 42, 22, 11, P.texto3)
        Gfx.Punto(x + (on ? 31 : 11), y + 11, on ? 7 : 6, on ? P.enAcento : P.texto2)
        this.Hit(id, x - 4, y - 6, 50, 34, fn)
    }
    static PonMotor(i, *) {
        Tema.motor := this.origenes[i], Tema.falla := false, Papel.clave := "", this.AplicaTema()
    }
    static PonTema(k, L, i) {
        Tema.%k% := L[i], this.AplicaTema()
    }
    static PonLetra(i) {
        Gfx.letra := i = 2 ? "Suave" : "Nítido", this.Refresca()
    }
    static PonAc(n) {
        Tema.acento := n, this.AplicaTema()
    }
    static Desliza(id, x, y, w, v, fn) {                    ; control deslizante de 0 a 1
        P := Tema.P, v := Max(0, Min(1, v)), px := x + 7 + (w - 14) * v, enc := this.sobre == id || this.presion == id
        Gfx.Caja(x + 4, y - 2, w - 8, 4, 2, P.texto3 & 0xFFFFFF | 0x60000000), Gfx.Caja(x + 4, y - 2, Max(4, px - x - 4), 4, 2, P.acento)
        Gfx.Punto(px, y, 7.5, P.tarjeta), Gfx.Aro(px, y, 7.5, P.borde, 1), Gfx.Punto(px, y, enc ? 5.4 : 4.4, P.acento)
        this.Hit(id, x - 4, y - 14, w + 8, 28, 0, ObjBindMethod(this, "DeslizaBaja", x, w, fn))
    }
    static DeslizaBaja(x, w, fn, mx, my, doble) {
        mv := (ax, ay) => fn.Call(Max(0, Min(1, (ax - x - 7) / (w - 14))))
        mv.Call(mx, my), this.arrastre := mv
    }
    static VidrioFn(k) => (v) => this.PonVidrio(k, Round(v * 100))
    static PonVidrio(k, v := "") {                          ; v vacío: da vuelta una llave
        if (k = "vidrioWin") {                              ; cambia el motor: se vuelve a aplicar el material
            Tema.vidrioWin := v, this.AplicaTema(), SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
            return
        }
        if (k = "todo") {                                   ; vuelve a los valores de fábrica
            for cl, d in Tema.vidrioD
                Tema.%cl% := d
            Tema.Arma(), Papel.reg := "", this.Refresca()
        } else if (v = "") {
            Tema.%k% := !Tema.%k%
            if (k = "vivo")
                this.AplicaTema()                           ; cambia si la ventana sale o no en las capturas
            else
                Papel.reg := "", this.Refresca()
        } else if (Tema.%k% != v) {
            Tema.%k% := v, Papel.reg := ""
            if (k = "capa" || k = "tinte" && Tema.UsaWindows())     ; cambian los colores de los fondos
                Tema.Arma()
            this.Refresca()
        }
        SetTimer(ObjBindMethod(this, "GuardaCfg"), -700)
    }
    static Pregunta(tit, txt, bot, campo := "", campos := 0) {
        this.pop := 0, this.dlg := {tit: tit, txt: txt, bot: bot, campo: campo, campos: campos ? campos : campo = "" ? [] : [[campo, ""]], cur: 1}, this.foco := campo, this.parpadeo := true, this.Refresca()
    }
    static PonZoom(i) {
        this.escala := this.zooms[i], Gfx.esc := this.dpi / 96 * this.escala / 100, this.Ubica(), this.Refresca()
    }
    static BTexto(id, x, y, w, h, t, fn, pr := false, ic := "", si := true) {      ; botón con texto
        P := Tema.P
        this.Fondo(id, x, y, w, h, 6, pr ? P.acento : P.num), Gfx.Borde(x, y, w, h, 6, P.borde), c := pr ? P.enAcento : si ? P.texto : P.texto3
        if (ic != "") {
            an := Gfx.Mide(t, 13.5, pr ? "s" : "n") + 24, Gfx.Icono(ic, x + (w - an) / 2, y + (h - 16) / 2, 16, c, 1.4), Gfx.Texto(t, x + (w - an) / 2 + 23, y - 1, an, h, 13.5, c, 0, pr ? "s" : "n")
        } else
            Gfx.Texto(t, x, y - 1, w, h, 13.5, c, 1, pr ? "s" : "n", true)
        this.Hit(id, x, y, w, h, si ? fn : 0)
    }

    ; ── Comandos propios ───────────────────────────────────────────────
    static Edita(nom := "", des := "", par := "", viejo := "") {
        this.editando := viejo, this.vista := "ajus"
        this.eds["cnom"].Pon(nom), this.eds["cdes"].Pon(des), this.eds["cpar"].Pon(par), this.eds["cnom"].undo := []
        this.Pregunta(viejo = "" ? "Nuevo comando" : "Cambiar el comando", "Al escribir el nombre, se abre lo que elijas."
            , [["Guardar", () => this.GuardaEd()], ["Archivo…", () => this.EligeEd(false)], ["Carpeta…", () => this.EligeEd(true)], ["Cancelar", 0]]
            , "cnom", [["cnom", "Nombre (sin espacios)"], ["cdes", "Qué abre (para abrir varias cosas, separalas con | )"], ["cpar", "Parámetros, si hacen falta"]])
    }
    static EnEd() => [Trim(this.eds["cnom"].t), Trim(this.eds["cdes"].t, " `t`""), Trim(this.eds["cpar"].t)]
    static EligeEd(carp) {
        q := this.EnEd(), this.gui.Opt("+OwnDialogs")
        r := carp ? DirSelect("*" EnvGet("USERPROFILE"), 3, "Elegí la carpeta") : FileSelect(3, EnvGet("USERPROFILE"), "Elegí qué va a abrir")
        if (r != "") {
            q[2] := q[2] = "" ? r : q[2] " | " r              ; si ya había algo, lo suma: un comando puede abrir varias cosas
            if (q[1] = "")
                SplitPath(r, , , , &n), q[1] := StrLower(RegExReplace(n, "[^\w\-.áéíóúñü]", ""))
        }
        this.Edita(q[1], q[2], q[3], this.editando)
    }
    static GuardaEd() {
        q := this.EnEd(), v := this.editando, mal := ""
        if (q[1] = "")
            mal := "Falta el nombre: es lo que vas a escribir para abrirlo."
        else if (q[1] ~= "[\s\\/:*?`"<>|]")
            mal := "El nombre no puede tener espacios ni los signos \ / : * ? `" < > |"
        else if (q[2] = "")
            mal := "Falta elegir qué abre."
        else if ((c := this.Cmd(q[1])) && c.nom != v)
            mal := "Ya hay un comando que se llama «" q[1] "»."
        if (mal != "")
            return this.Pregunta("No se pudo guardar", mal, [["Volver", () => this.Edita(q[1], q[2], q[3], v)]])
        if (v != "" && (c := this.Cmd(v)))
            c.nom := q[1], c.des := q[2], c.par := q[3]
        else
            this.cmds.Push({nom: q[1], des: q[2], par: q[3]})
        this.GuardaCmds(), this.Sugiere(), this.Aviso("Listo: escribí «" q[1] "» en Ejecutar para abrirlo")
    }
    static BorraCmd(n) {
        this.Pregunta("¿Borrar «" n "»?", "Solo se borra el comando. Lo que abría queda donde está.", [["Borrar", () => this.BorraCmd1(n)], ["Cancelar", 0]])
    }
    static BorraCmd1(n) {
        for c in this.cmds
            if (c.nom = n) {
                this.cmds.RemoveAt(A_Index)
                break
            }
        this.GuardaCmds(), this.Sugiere()
    }
    static Suelta(L) {                                      ; soltar un archivo en la ventana crea un comando
        if (!L.Length || this.dlg)
            return
        this.Muestra(), r := L[1], SplitPath(r, , , , &n)
        this.Edita(StrLower(RegExReplace(n, "[^\w\-.áéíóúñü]", "")), r)
    }

    ; ── Dibujo ─────────────────────────────────────────────────────────
    static dibTipo := Map("hist", "reloj", "cmd", "term", "prog", "ventana", "propio", "rayo", "mio", "ventana", "carpeta", "carpeta", "archivo", "hoja", "web", "lupa")
    static Pinta(W, H, zona := 0) {
        P := Tema.P, this.hitsN := [], this.clips := [], this.limV := this.lim
        if !zona
            this.lim := Map()
        Gfx.Zona(zona)
        if zona
            this.Clip(zona*)
        DllCall("gdiplus\GdipSetTextRenderingHint", "ptr", Gfx.g, "int", Gfx.Suavizado())
        Gfx.Limpia(Tema.opaco ? (P.fondo | 0xFF000000) : P.fondo)
        vidrio := Tema.material = "HyperGlass" && !Tema.opaco
        if vidrio
            Gfx.Degrade(0, 0, W, 130, 0, P.oscuro ? 0x20FFFFFF : 0x50FFFFFF, 0x00FFFFFF)
        Gfx.Icono("ejec", 14, 11, 18, P.acento, 1.5), Gfx.Texto(this.nombre, 42, 4, 220, 34, 13, P.texto, 0, "n")
        x := W - 44
        if (v := this.Brillo("w.cerrar"))
            Gfx.Caja(x, 0, 60, 34, 0, (Round(v * 255) << 24) | 0xC42B1C)
        Gfx.Icono("cerrar", x + 15, 10, 14, v > 0.5 ? 0xFFFFFFFF : P.texto, 1.1), this.Hit("w.cerrar", x, 0, 44, 34, () => this.Oculta())
        this.BIcono("b.ajus", W - 84, 5, 34, 30, "ajus", () => this.Ajustes(), this.vista = "ajus")
        Actualiza.Arriba(W - 94, 7, true)
        if (Actualiza.est = "hay")
            Gfx.Punto(W - 56, 11, 4, P.acento)
        if (this.vista = "ajus")
            this.VAjus(0, 42, W, H - 42)
        else
            this.VEjec(W, H)
        if vidrio
            Gfx.Borde(0, 0, W, H, 8, P.oscuro ? 0x38FFFFFF : 0x90FFFFFF, 1.2)
        else if !Tema.opaco
            Gfx.Borde(0, 0, W, H, 8, P.borde)
        if (this.avisoT != "") {
            an := Min(W - 40, Gfx.Mide(this.avisoT, 13) + 36), x := (W - an) / 2, y := H - 64
            this.Sombra(x, y, an, 34), Gfx.Texto(this.avisoT, x + 12, y - 1, an - 24, 34, 13, P.texto, 1, "n", true)
        }
        if this.dlg
            this.PintaDlg(W, H)
        if this.pop
            this.PintaPop(W, H)
        this.FinPinta(zona)
    }
    static FinPinta(zona) {
        if zona
            this.ClipFin(), Gfx.Zona()
        else {
            this.hits := this.hitsN, this.rects := Map()
            for q in this.hits
                this.rects[q.id] := [q.x, q.y, q.w, q.h]
            viejos := []
            for id in this.anim
                if !this.rects.Has(id)
                    viejos.Push(id)
            for id in viejos
                this.anim.Delete(id)
        }
    }
    static VEjec(W, H) {
        P := Tema.P, x := 20, cw := W - 40, e := this.eds["cmd"]
        Gfx.Texto("Escribí el nombre de un programa, una carpeta, un documento o una página web.", x, 46, cw, 24, 13, P.texto2, 0, "n", true)
        this.Campo("cmd", x, 76, cw, 42, false, this.error != "")
        if (e.t = "" && this.foco = "cmd")
            Gfx.Texto("Por ejemplo: cmd, %temp% o google.com", x + 12, 76, cw - 24, 42, 15, P.texto3)
        y := 126
        if (this.error != "")
            Gfx.Icono("aviso", x, y + 3, 15, P.peligro, 1.4), Gfx.Texto(this.error, x + 22, y, cw - 22, 22, 12.5, P.peligro, 0, "n", true), y += 26
        if (this.titSug != "")
            Gfx.Texto(this.titSug, x + 2, y, 200, 22, 12, P.texto3, 0, "s"), y += 24
        y0 := y, al := H - 74 - y0, yy := this.AbreZona("lista", 8, y0, W - 16, al)
        for o in this.sug {
            yi := yy + (A_Index - 1) * 46
            if (yi > y0 + al || yi + 46 < y0)
                continue
            id := "s" A_Index, on := A_Index = this.selI
            this.Fondo(id, 12, yi + 2, W - 30, 42, 7, on ? P.sel : 0)
            if on
                Gfx.Caja(12, yi + 14, 3, 18, 1.5, P.acento)
            this.DibIco(o, 26, yi + 13)
            if (o.det = "")
                Gfx.TextoC(o.tipo = "web" ? Tr(o.nom) : o.nom, 56, yi + 2, W - 96, 42, 14, P.texto, 0, "n", true)
            else
                Gfx.TextoC(o.tipo = "web" ? Tr(o.nom) : o.nom, 56, yi + 4, W - 96, 20, 14, P.texto, 0, "n", true), Gfx.Texto(o.det, 56, yi + 23, W - 96, 18, 12, P.texto3, 0, "n", true)
            this.Hit(id, 12, yi + 2, W - 30, 42, this.EjecFn(o), , , this.ItemMenu(o))
        }
        if !this.sug.Length
            Gfx.Texto("Enter para abrir «" Trim(e.t) "»", 20, y0 + 10, W - 40, 22, 13, P.texto3, 0, "n", true)
        this.CierraZona("lista", yy + this.sug.Length * 46 + 4)
        y := H - 58, Gfx.Linea(0, y - 10.5, W, y - 10.5, P.divisor)
        this.BTexto("b.exa", 20, y, 120, 36, "Examinar…", () => SetTimer(() => this.Examina(), -1))
        bw := Gfx.Mide("Como administrador", 13.5) + 52
        this.BTexto("b.adm", W - 20 - 110 - 8 - bw, y, bw, 36, "Como administrador", () => SetTimer(this.Ejecuta.Bind(this, true), -1), false, "escudo")
        this.BTexto("b.abrir", W - 130, y, 110, 36, "Abrir", () => SetTimer(this.Ejecuta.Bind(this, false), -1), true)
    }
    static EjecFn(o) => () => SetTimer(this.Ejecuta.Bind(this, false, o.t, o.tipo = "web"), -1)
    static ItemMenu(o) {
        if (o.tipo = "web")
            return () => this.Menu("ctx", this.mx, this.my, [this.I("Buscar en " this.buscador, "", this.EjecFn(o))])
        L := [this.I("Abrir", "", this.EjecFn(o)), this.I("Abrir como administrador", "", () => SetTimer(this.Ejecuta.Bind(this, true, o.t), -1))]
        if ((r := this.RutaDe(o)) != "")
            L.Push(this.I("Abrir ubicación", "", () => SetTimer(() => (this.Ubicacion(r), this.Oculta()), -1)))
        if (o.tipo = "hist")
            L.Push("-"), L.Push(this.I("Quitar del historial", "Mayús+Supr", () => this.Olvida(o.t)))
        if (o.tipo = "propio" && (c := this.Cmd(o.t)))
            L.Push("-"), L.Push(this.I("Cambiar el comando", "", () => this.Edita(c.nom, c.des, c.par, c.nom)))
        return () => this.Menu("ctx", this.mx, this.my, L)
    }

    ; ── Ajustes ────────────────────────────────────────────────────────
    static modos := ["Sistema", "Oscuro", "Claro"], intensidades := ["Más transparente", "Normal", "Más opaco"], origenes := ["Automático", "Windows", "Fondo de pantalla"], zooms := [90, 100, 110, 125]
    static VAjus(x, y, w, h) {
        P := Tema.P, an := Min(760, w - 40), xi := x + (w - an) / 2, wi := an, cw := Min(200, wi * 0.4)
        yy := this.AbreZona("ajus", x, y, w - 2, h - 2)
        yy := this.Titulo("Ajustes", "Se aplican al instante y quedan guardados.  ·  Versión " this.version, xi, yy) - 4
        F := (t, s, al := 62) => (Gfx.Caja(xi, yy, wi, al, 7, P.fun), Gfx.Borde(xi, yy, wi, al, 7, P.borde), Gfx.Texto(t, xi + 16, yy + 10, wi - cw - 50, 22, 14, P.texto, 0, "n", true), Gfx.Texto(s, xi + 16, yy + 32, wi - cw - 46, 18, 12, P.texto3, 0, "n", true), yy += al + 5, yy - al - 5)
        S := (t) => (Gfx.Texto(t, xi + 2, yy + 6, 300, 24, 13, P.texto2, 0, "s"), yy += 34)
        cx := xi + wi - cw - 14, K := (id, q, L, i, fn) => this.Combo(id, cx, q + 13, cw, 36, L, i, fn)
        V := (id, q, k, fn := 0) => this.Llave(id, xi + wi - 58, q + 20, this.%k%, () => (this.%k% := !this.%k%, fn ? fn.Call() : 0, this.GuardaCfg()))
        AC := () => (S("Actualizaciones"), q := F(Actualiza.Titulo, Actualiza.Detalle), Actualiza.Boton(cx, q + 13, cw), q := F("Buscar actualizaciones automáticamente", Actualiza.DetCada), this.Combo("asac", cx, q + 13, cw, 36, Actualiza.cadaT, Actualiza.Cual, (i) => Actualiza.PonCada(i)))
        AC()
        S("Idioma"), K("aidm", F("Idioma de los menús y botones", "Language · Idioma"), Lengua.nombres, Lengua.lang = "en" ? 2 : 1, ObjBindMethod(this, "PonIdioma"))
        S("Comandos propios")
        Gfx.Texto("Una palabra que abre lo que quieras. También podés soltar un archivo en esta ventana.", xi + 2, yy - 6, wi, 20, 12, P.texto3, 0, "n", true), yy += 18
        for c in this.cmds {
            q := F(c.nom, c.des (c.par = "" ? "" : "  " c.par), 54), id := "cm" A_Index
            this.BIcono(id "e", xi + wi - 92, q + 11, 34, 32, "lapiz", this.EditaFn(c))
            this.BIcono(id "b", xi + wi - 52, q + 11, 34, 32, "borrar", this.BorraFn(c.nom))
        }
        this.BTexto("acmd", xi, yy, 190, 36, "Agregar comando", () => this.Edita(), false, "mas"), yy += 50
        S("Atajo y arranque")
        V("awr", F("Abrir con Win+R", this.winR ? "Reemplaza al Ejecutar de Windows" : "Win+R abre el Ejecutar de Windows"), "winR", () => this.PonWinR())
        V("aini", F("Iniciar con Windows", "Necesario para que Win+R funcione desde que prendés la PC"), "inicio", () => this.PonInicio())
        V("aban", F("Ícono en la bandeja", "Junto al reloj, para abrirlo o cerrarlo con el mouse"), "bandeja", () => this.PonBandeja())
        V("amio", F("Usar mis programas", "calc, notepad y grabadora abren Calculadora, Bloc y Grabadora Moderna, si están instalados"), "mios", () => this.Sugiere())
        V("arec", F("Recordar lo que ejecuto", "Para sugerirlo la próxima vez"), "recordar", () => (this.recordar ? 0 : (this.hist := [], this.GuardaHist()), this.Sugiere()))
        q := F("Buscar en internet", "Lo que no es un comando, en el navegador"), K("abus", q, this.buscadores, this.Ind(this.buscadores, this.buscador), (i) => (this.buscador := this.buscadores[i], this.GuardaCfg(), this.Sugiere()))
        q := F("Borrar el historial", (n := this.hist.Length) = 0 ? "Está vacío" : (n = 1 ? "1 cosa que abriste" : n " cosas que abriste") ". No borra tus comandos propios"), this.BTexto("ahis", cx, q + 13, cw, 36, "Borrar", () => (this.hist := [], this.GuardaHist(), this.Sugiere(), this.Aviso("Se borró el historial. Tus comandos propios siguen")))
        S("Apariencia")
        K("amat", F("Material de la ventana", Tema.material = "Sólido" ? "Tono liso, sin transparencia" : Tema.plano ? (Tema.material = "Acrílico" && Tema.motor = "Automático" && !Tema.SinTransp() ? "Gris acrílico liso, igual que en rustyfiles" : "Tono liso: tu Windows no está mostrando la transparencia") : Tema.falso ? (Papel.Vivo() ? "Vidrio en vivo: se ve lo que hay detrás de la ventana" : "Dibujado por el programa con tu fondo de pantalla") : "Dibujado por Windows"), Tema.materiales, this.Ind(Tema.materiales, Tema.material), ObjBindMethod(this, "PonTema", "material", Tema.materiales))
        K("aton", F("Color de fondo", Tema.opaco && Tema.P.oscuro ? "El de cada material, o el gris azulado del tema graphite de rustyfiles" : "Se nota en el tema oscuro y con el fondo liso"), Tema.tonos, this.Ind(Tema.tonos, Tema.tono), ObjBindMethod(this, "PonTema", "tono", Tema.tonos))
        K("amot", F("Origen del efecto", Tema.motor = "Fondo de pantalla" ? "Todos los materiales, menos Sólido, muestran tu fondo desenfocado" : "Automático elige lo mejor para cada material"), this.origenes, this.Ind(this.origenes, Tema.motor), ObjBindMethod(this, "PonMotor"))
        K("aint", F("Transparencia", Tema.opaco ? "Con este material no cambia nada: el fondo es liso" : "Cuánto se ve lo que hay detrás"), this.intensidades, this.Ind(this.intensidades, Tema.intens), ObjBindMethod(this, "PonTema", "intens", this.intensidades))
        if (Tema.material = "HyperGlass" && !Tema.plano) {   ; HyperGlass: los mismos ajustes que rustyfiles
            K("avmo", F("Motor del vidrio", Tema.vidrioWin ? Tema.porque : "Propio: todos los ajustes, quieto al arrastrar"), ["Windows", "Propio"], Tema.vidrioWin ? 1 : 2, (i) => this.PonVidrio("vidrioWin", i = 1))
            if Tema.UsaWindows() {                           ; el desenfoque lo pone Windows: solo se elige el tinte y la capa
                q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                for r in [["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"], ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                    q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                    this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                    Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                }
            } else {
                q := F("Ver lo que hay detrás", !Papel.vivoOk ? "Tu Windows no lo permite: se ve el fondo de pantalla" : Tema.vivo ? "En vivo: íconos y ventanas de atrás" : "Solo el fondo de pantalla. La ventana sale en las capturas")
                this.Llave("avvi", xi + wi - 58, q + 20, Tema.vivo && Papel.vivoOk, () => this.PonVidrio("vivo"))
                if Papel.Vivo() {
                    q := F("Configuración de HyperGlass", "Los cambios se ven al instante"), this.BTexto("avre", xi + wi - 214, q + 13, 200, 36, "Restablecer valores", () => this.PonVidrio("todo"))
                    for r in [["escarcha", "Escarcha", "Cuánto se desenfoca. En 0 es transparente"]
                        , ["tinte", "Tinte", "Cuánto tono del tema va encima del vidrio"]
                        , ["refraccion", "Refracción de bordes", "Cuánto desvían los bordes lo de atrás"], ["saturacion", "Saturación de color", "Qué tan intensos se ven los colores"]
                        , ["capa", "Capa de superficie", "Cuánto cubren el vidrio los fondos. Muy baja, cuesta leer"]] {
                        q := F(r[2], r[3]), cl := r[1]                ; ojo: no usar «k», que es la misma variable que K
                        this.Desliza("av" cl, xi + wi - 214, q + 31, 160, Tema.%cl% / 100, this.VidrioFn(cl))
                        Gfx.TextoC(Tema.%cl%, xi + wi - 50, q + 20, 36, 22, 13, P.texto2, 2)
                    }
                    q := F("Sin refracción si está maximizada", "Desactiva la refracción de bordes en las ventanas maximizadas"), this.Llave("avrm", xi + wi - 58, q + 20, Tema.refMax, () => this.PonVidrio("refMax"))
                    q := F("Congelar el vidrio cuando no esté al frente", "Guarda la última imagen y gasta menos"), this.Llave("avco", xi + wi - 58, q + 20, Tema.congela, () => this.PonVidrio("congela"))
                }
            }
        }
        K("amod", F("Tema", "Oscuro, claro o el que use Windows"), this.modos, this.Ind(this.modos, Tema.modo), ObjBindMethod(this, "PonTema", "modo", this.modos))
        q := F("Color de acento", Tema.acento = "Sistema" ? "Sistema (el de Windows)" : Tema.acento), px := xi + wi - 14 - Tema.ordenCol.Length * 28
        for n in Tema.ordenCol {
            c := n = "Sistema" ? 0 : 0xFF000000 | Tema.colores[n][P.oscuro ? 1 : 2], id := "ac" n, mx := px + 14
            if c
                Gfx.Punto(mx, q + 31, 9, c)
            else
                Gfx.Aro(mx, q + 31, 8.5, P.texto2, 1.4), Gfx.Texto("A", mx - 9, q + 21, 18, 19, 11, P.texto2, 1, "s")
            if (Tema.acento = n)
                Gfx.Aro(mx, q + 31, 12, P.texto, 1.6)
            else if (this.sobre == id)
                Gfx.Aro(mx, q + 31, 12, P.texto3, 1.2)
            this.Hit(id, px, q + 17, 28, 28, ObjBindMethod(this, "PonAc", n)), px += 28
        }
        K("azoo", F("Tamaño de la interfaz", "Agranda o achica menús y botones"), ["90 %", "100 %", "110 %", "125 %"], this.Ind(this.zooms, this.escala, 2), ObjBindMethod(this, "PonZoom"))
        K("alet", F("Letra de los menús", "Nítido usa el ClearType de Windows cuando el fondo es liso"), ["Nítido", "Suave"], Gfx.letra = "Suave" ? 2 : 1, ObjBindMethod(this, "PonLetra"))
        q := F("Animaciones", "Al minimizar, maximizar y pasar el mouse"), this.Llave("aani", xi + wi - 58, q + 20, this.animV, () => this.AlternaAnim())
        S("Más")
        q := F("Ejecutar de Windows", "El cuadro original, por si lo necesitás"), this.BTexto("awin", cx, q + 13, cw, 36, "Abrir", () => SetTimer(() => this.AbreWindows(), -1))
        q := F("Cerrar Ejecutar Moderno", "Win+R vuelve a abrir el de Windows hasta que lo abras otra vez"), this.BTexto("asal", cx, q + 13, cw, 36, "Cerrar", () => SetTimer(() => ExitApp(), -1))
        Gfx.Texto("Hecho por EsqueletonBX con AutoHotkey 2.0.35. No necesitás instalar AutoHotkey para usarlo.", xi + 2, yy + 8, wi, 22, 12, P.texto3), yy += 44
        this.CierraZona("ajus", yy)
    }
    static EditaFn(c) => () => this.Edita(c.nom, c.des, c.par, c.nom)
    static BorraFn(n) => () => this.BorraCmd(n)
}
; quita medio emoji de las puntas: una expresión regular no acepta caracteres cortados
Sano(s) {
    if (s != "" && (NumGet(StrPtr(s), "ushort") & 0xFC00) = 0xDC00)
        s := SubStr(s, 2)
    if (s != "" && (NumGet(StrPtr(s), (StrLen(s) - 1) * 2, "ushort") & 0xFC00) = 0xD800)
        s := SubStr(s, 1, -1)
    return s
}
