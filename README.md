# VelaGod: cuándo comprar y cuándo vender Bitcoin según el dólar y la liquidez

App de iOS (SwiftUI + Swift Charts, iOS 17 o posterior) que reproduce los gráficos DXY vs Bitcoin
del hilo de @GustavoBolsa / @MengerMindOpnr, convierte el patrón en una señal de compra y añade
una señal de venta basada en la liquidez (dólar y Fed), con precios de venta recomendados.

## Pestañas

- **¿Compro?**: la respuesta al grano en cuatro veredictos (Compra, Compra poco a poco, Espera, se acerca, y Espera),
  con el porqué en tres pilares (dólar, precio de BTC y valoración), qué hacer ahora y una guía de cuándo comprar.
- **¿Vendo?**: veredicto de venta (Vende, Vende por tramos, Vigila, Mantén), **precio de venta recomendado**
  y plan en tres tramos del 25 % con su precio, protección por la media de 20 semanas, pilares (dólar, liquidez,
  valoración y euforia), señales de techo y desglose de la puntuación de venta.
- **Señal**: puntuación de compra de 0 a 100, veredicto (Compra fuerte, Acumulación, Neutral o Esperar),
  plan de acción y lista de gatillos con los niveles concretos que tienen que romperse
  (por ejemplo, "el DXY tiene que cerrar la semana por debajo de 104,2").
- **Gráficos**: DXY y BTC (escala log) con las bandas del gráfico de referencia
  (rojo: el dólar sube fuerte y BTC cae; gris: el dólar sube fuerte y BTC sube),
  triángulos verdes en las señales de compra y rojos en las de venta, la liquidez neta de la Fed y las curvas de
  puntuación de compra y de venta. Periodo: todo, 10, 5 o 2 años.
- **Histórico**: compras y ventas pasadas con su rentabilidad a 26 y 52 semanas, la peor caída posterior
  y, en las ventas, la caída evitada y la subida que se dejó por el camino.

La primera vez que se abre, la app muestra una introducción, pide permiso para los avisos y hay que aceptar el
aviso legal. El menú superior da acceso a Ajustes y avisos (con un aviso de prueba), a la introducción y a Acerca de.

## Modelo (velas semanales)

| Componente | Peso | Regla |
|---|---|---|
| Giro del dólar | 35 | DXY bajo su media de 13 semanas, con la media bajando, tras un rally fuerte (más del 4 % en 26 semanas) en los últimos 9 meses. Más puntos cuanto más lejos del máximo anual. Si el dólar sigue apretando: 0. |
| Caída de BTC desde máximos | 30 | Proporcional hasta un 70 % de caída. |
| Valoración | 20 | Precio frente a la media de 200 semanas (1x o menos: completo; 2x o más: 0). |
| Castigo reciente | 15 | Caída de BTC en 26 semanas (40 % o más: completo). |

Señal histórica: primera semana con puntuación igual o superior a 60 (ajustable), con 26 semanas mínimas entre señales.

## Modelo de venta

Idea: BTC sube cuando sobra liquidez y los techos llegan cuando, con BTC caro y eufórico, la liquidez se retira.

| Componente | Peso | Regla |
|---|---|---|
| Liquidez | 35 | Dólar (20): sube fuerte, 20; firme, 14; neutral, 7; bajando, 0. Liquidez neta de la Fed (15): WALCL − WTREGEN − RRPONTSYD de FRED; completo si cae un 5 % en 13 semanas, cero si sube un 2 %. Sin datos de FRED, el dólar puntúa sobre 35. |
| Valoración | 30 | Precio frente a la media de 200 semanas (1,5x: 0; 2,8x o más: completo). |
| Cerca de máximos | 15 | A un 5 % o menos del máximo: completo; a un 25 % o más: 0. |
| Euforia | 20 | Subida en 26 semanas (20 %: 0; 100 % o más: completo). |

**Precio de venta recomendado**: el precio de BTC al que la puntuación de venta alcanzaría el umbral (tramo 1),
el umbral + 10 (tramo 2) y el umbral + 20 (tramo 3), con el dólar y la liquidez de esta semana (búsqueda binaria,
la puntuación solo crece con el precio). Si no se alcanza ni con 8 veces el precio actual, la app lo indica: la venta
llegaría por un cambio de liquidez, no por precio. Protección adicional: cierre semanal por debajo de la media de 20 semanas.

Los tres umbrales (dólar fuerte, compra y venta) se cambian en Ajustes.

## Actualización de datos por Internet

Los datos se descargan de Yahoo Finance (`DX-Y.NYB` y `BTC-USD`, velas semanales pedidas con `period1`/`period2`,
porque con `range=max` Yahoo devuelve velas mensuales o trimestrales; sin clave de API) y de FRED
(`WALCL`, `WTREGEN` y `RRPONTSYD` en CSV, sin clave; si FRED falla se reutiliza la última liquidez guardada).
La app se actualiza sola:

- al abrirse y cada vez que vuelve a primer plano (si los datos tienen más de 10 minutos);
- cada 15 minutos mientras está abierta;
- al recuperar la conexión, si la última descarga falló;
- en segundo plano (Background App Refresh, aproximadamente cada 2 horas o cuando iOS lo permita) y envía un aviso
  si BTC entra o sale de la zona de compra o de venta, si se acerca a ellas o si el dólar confirma el giro. Los avisos también se
  muestran con la app abierta y cada tipo se envía como mucho una vez cada 3 días;
- manualmente, deslizando hacia abajo o con el botón de refrescar.

Sin conexión muestra los últimos datos guardados y un aviso. Para el segundo plano deben estar activadas
Ajustes del iPhone, General, Actualización en segundo plano, y las notificaciones de la app.

## Descargar el .ipa

Cada cambio en `main` se compila en GitHub Actions (macOS) y el .ipa sin firmar se publica en
[Releases](../../releases/tag/dxybitcoin-latest). Instálalo con Sideloadly o AltStore, que lo firman con tu Apple ID.

## Instalar en el iPhone desde Xcode

1. En un Mac con **Xcode 16 o posterior**, abre `DXYBitcoin.xcodeproj`.
2. Target DXYBitcoin, pestaña *Signing & Capabilities*: elige tu *Team* (sirve el Apple ID gratuito)
   y, si hace falta, cambia el *Bundle Identifier* por uno único.
3. Conecta el iPhone, selecciónalo como destino y pulsa Run (⌘R).
   La primera vez: Ajustes del iPhone, General, VPN y gestión de dispositivos, confiar en el desarrollador,
   y activar el Modo desarrollador si lo pide.

Con Apple ID gratuito la app caduca a los 7 días (basta con volver a ejecutarla desde Xcode);
con cuenta de desarrollador de pago, un año, o distribúyela por TestFlight.

Con Xcode 15: crea un proyecto nuevo de app iOS (SwiftUI) llamado DXYBitcoin y arrastra los `.swift`
de la carpeta `DXYBitcoin/`, sustituyendo el `ContentView.swift` y el archivo `App` que genera Xcode.

## Aviso

Herramienta de análisis personal. La correlación negativa DXY/BTC es histórica y con pocos ciclos;
puede romperse. No es asesoramiento financiero.
