# Mis turnos

Calendario anual para iOS 26, escrito en SwiftUI con controles Liquid Glass del sistema.

- En la web: **Resumen → Exportar calendario**. Guarda el `.js` en Archivos.
- En iOS: **Importar calendario**. El archivo se lee como datos; no se ejecuta código JavaScript.
- Para localizarlo desde Scriptable, exporta el `.js` a una carpeta de Archivos a la que Scriptable tenga acceso, por ejemplo su propia carpeta en iCloud Drive. Se usa el mismo formato `mis-turnos.calendario.v1` que en la web.

No se incluye ningún cuadrante en el código ni se sincronizan datos con la web. La app guarda los turnos y cambios en el dispositivo. Las capturas de las pruebas usan un calendario ficticio.

Para compilar: Xcode 26.3 y XcodeGen. Ejecuta `xcodegen generate` y abre `MisTurnos.xcodeproj`. El flujo de verificación en GitHub usa `macos-15` y empaqueta una IPA ad hoc, sin publicar una versión de la app.
