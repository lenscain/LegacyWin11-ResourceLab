# Hoja de ruta

## v0.1.0 — Diagnóstico de solo lectura

- [x] Inventario básico del equipo.
- [x] Muestra breve de CPU y memoria.
- [x] Ranking de procesos por CPU calculada y memoria residente.
- [x] Inventario de entradas comunes de inicio.
- [x] Umbrales de revisión explicables.
- [x] Exportación JSON/CSV.
- [x] Monitorización en CSV.
- [x] Pruebas smoke en Windows PowerShell 5.1 y PowerShell 7.

## v0.2.0 — Comparador de líneas base

- [ ] Comparar dos informes JSON con el mismo esquema.
- [ ] Mostrar diferencias de CPU, RAM, procesos y arranque.
- [ ] Añadir etiquetas para reposo, juego, Discord, FL Studio y edición.
- [ ] Resaltar diferencias estadísticamente débiles o capturas no comparables.

## v0.3.0 — Recomendaciones específicas de hardware

- [ ] Recomendaciones diferenciadas para CPU de 4 núcleos/8 hilos y 16 GB RAM.
- [ ] Inspección más completa de mecanismos de inicio sin deshabilitarlos.
- [ ] Diagnóstico opcional de controladores y eventos relevantes.
- [ ] Recolección GPU opcional mediante interfaces soportadas por el fabricante, sin modificar perfiles.

## v0.4.0 — Ajustes reversibles opt-in

- [ ] Solo ajustes de bajo riesgo y con beneficio medible.
- [ ] Previsualización y consentimiento explícito por ajuste.
- [ ] Backup, log y función de restauración.
- [ ] No tocar servicios esenciales ni seguridad.

## v1.0.0 — Perfiles por carga de trabajo

- [ ] Perfiles comparables para juego, streaming/Discord, audio y edición.
- [ ] Validación en múltiples equipos, no solo en el PC de referencia.
- [ ] Documentación de límites, efectos secundarios y evidencia por ajuste.
