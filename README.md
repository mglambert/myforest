# MyForest para macOS 🌲

Aplicación nativa de escritorio para **macOS** (escrita en **Swift y SwiftUI**) inspirada en **Forest** para iPhone. Combina un sistema **Pomodoro por tareas** con una visualización **isométrica 2.5D** de tu bosque personal y integración con la **barra de menús (Menu Bar)** de macOS.

## Características Principales

- **Temporizador Pomodoro Minimalista**:
  - Selección de tarea activa con etiqueta de color e icono.
  - 6 especies de árboles vectoriales (*Pino Alpino*, *Roble Frondoso*, *Cerezo Sakura*, *Bambú Zen*, *Limonero*, *Cedro Dorado*).
  - 5 etapas progresivas de crecimiento en tiempo real (*Semilla*, *Brote*, *Plántula*, *Árbol Joven*, *Árbol Maduro*).
  - **Periodo de gracia de 10 segundos**: Puedes cancelar durante los primeros 10 segundos sin penalización. Si te rindes después, el árbol se **marchita** y queda registrado en tu parcela.
  - Botón de prueba rápida **⚡15s** para observar el ciclo completo de crecimiento en 15 segundos.
- **Parcela Isométrica 2.5D Interactiva (`Bosque`)**:
  - Terreno flotante 2.5D estilo Forest que escala automáticamente según la cantidad de árboles plantados.
  - Filtros por **Día**, **Semana**, **Mes** y **Año**, además de filtro por **Tarea**.
  - Haz clic sobre cualquier árbol plantado para inspeccionar a qué tarea pertenece, su duración, hora y nota.
- **Gestión de Tareas y Estadísticas (`Tareas`)**:
  - Creación y eliminación de tareas con colores, iconos y metas diarias en minutos/Pomodoros.
  - Gráficos nativos con **Swift Charts** que muestran la distribución del tiempo invertido por tarea.
- **Integración Nativa con macOS**:
  - **Menu Bar Extra**: Muestra el temporizador activo (`🌲 24:59`) directamente en la barra superior de macOS con controles rápidos.
  - **Always on Top (📌)**: Fija la ventana flotando sobre el resto de aplicaciones mientras trabajas.

## Compilación y Ejecución

### Ejecutar pruebas unitarias
```bash
./scripts/run_tests.sh
```

### Empaquetar y abrir `MyForest.app`
```bash
./scripts/bundle_app.sh
open build/MyForest.app
```
