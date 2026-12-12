# Módulo 1: Datos Semiestructurados — XML, XPath y XQuery

Este módulo implementa la ingesta, consulta y transformación del catálogo heterogéneo de distribuidoras de **Cineverse Cloud** usando **XML**, **XPath** y **XQuery 3.1** con **BaseX**.

---

## 1. Archivos del Módulo

| Archivo | Propósito |
| :--- | :--- |
| `syndication_feed.xml` | Catálogo fuente en formato XML con **15 películas** (`MOV-01`–`MOV-15`) de múltiples distribuidoras (*Warner Bros*, *Universal Pictures*, *Buena Vista Pictures*, *Orion Pictures*, *Newmarket Films*, *New Line Cinema*, *CJ Entertainment*, *20th Century Fox*, *Sony Pictures Classics*). Incluye atributos (`@id`, `@distributor`, `@awards`), nodos semiestructurados opcionales (p. ej. `<subtitles>` omitido en algunos títulos), géneros, reparto y especificaciones técnicas. |
| `xpath1.xq` | Consulta XPath 1: títulos en resolución `4K-HDR` que cuenten con pista de audio `es-MX`. |
| `xpath2.xq` | Consulta XPath 2: directores con atributo `@awards` en películas del género `Sci-Fi`. |
| `xquery.xq` | Transformación XQuery FLWOR: filtra películas con `rating > 7.5`, ordena por `year` descendente y exporta el catálogo limpio en formato JSON a `movies.json` usando ruta relativa portable (`file:resolve-path("movies.json", file:base-dir())`). |
| `movies.json` | Salida generada por `xquery.xq` con **10 películas** listas para importarse en MongoDB (`cineverse_db.media_catalog`). |

---

## 2. Herramienta Utilizada y Ejecución

- **Motor XPath / XQuery:** [BaseX](https://basex.org/) (compatible con XQuery 3.1 y módulo `file:`).

### Ejecución por línea de comandos (desde la raíz `CineverseCloud/`)

```powershell
# Consulta XPath 1
basex -i xml/syndication_feed.xml xml/xpath1.xq

# Consulta XPath 2
basex -i xml/syndication_feed.xml xml/xpath2.xq

# Transformación XQuery FLWOR -> genera xml/movies.json
basex -i xml/syndication_feed.xml xml/xquery.xq
```

### Ejecución en BaseX GUI
1. Crear o abrir una base de datos/contexto a partir de `xml/syndication_feed.xml`.
2. Abrir `xml/xpath1.xq`, `xml/xpath2.xq` o `xml/xquery.xq` desde el editor y ejecutar (`Ctrl+Enter`).
3. Al ejecutar `xml/xquery.xq`, `movies.json` se escribe automáticamente en la misma carpeta `xml/`.

---

## 3. Resultados Verificados

### XPath 1 (`xpath1.xq`)
**Expresión:**
```xquery
//movie[tech_specifications//resolution='4K-HDR' and tech_specifications//audio="es-MX"]/title/text()
```

**Salida:**
```text
Inception
Parasite
Oppenheimer
Barbie
Whiplash
```

---

### XPath 2 (`xpath2.xq`)
**Expresión:**
```xquery
//movie[genres//genre='Sci-Fi']/director[@awards]/text()
```

**Salida:**
```text
James Cameron
Christopher Nolan
```
> *Nota:* *The Butterfly Effect* (`MOV-06`) pertenece al género `Sci-Fi`, pero su director (*Eric Bress*) no posee el atributo `@awards`, por lo que queda excluido correctamente.

---

### XQuery FLWOR (`xquery.xq`)
Filtra `xs:decimal($movie/rating) > 7.5`, ordena por `xs:integer($movie/year) descending` y serializa el resultado a `xml/movies.json`.

**Resumen de salida (`movies.json` — 10 de 15 películas):**

| `_id` | Título | Año | Rating | Distribuidora |
| :---: | :--- | :---: | :---: | :--- |
| `MOV-02` | The Odyssey | 2026 | 8.5 | Universal Pictures |
| `MOV-10` | Oppenheimer | 2023 | 8.3 | Universal Pictures |
| `MOV-08` | Parasite | 2019 | 8.5 | CJ Entertainment |
| `MOV-14` | Whiplash | 2014 | 8.5 | Sony Pictures Classics |
| `MOV-07` | Inception | 2010 | 8.8 | Warner Bros |
| `MOV-06` | The Butterfly Effect | 2004 | 7.6 | New Line Cinema |
| `MOV-03` | Toy Story | 1995 | 8.3 | Buena Vista Pictures |
| `MOV-13` | Home Alone | 1990 | 7.7 | 20th Century Fox |
| `MOV-04` | The Terminator | 1984 | 8.1 | Orion Pictures |
| `MOV-01` | The Exorcist | 1973 | 8.1 | Warner Bros |

> Quedan excluidas las 5 películas con `rating <= 7.5`: *The Passion of the Christ* (`7.2`), *The Mask* (`6.9`), *Barbie* (`6.8`), *The Fast and the Furious* (`6.8`) y *The Polar Express* (`6.6`).
