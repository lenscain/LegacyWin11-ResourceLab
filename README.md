# LegacyWin11 ResourceLab

**Diagnóstico y optimización medible de Windows 11 en equipos con hardware veterano.**

LegacyWin11 ResourceLab nace para estudiar el uso innecesario de CPU, RAM, disco y aplicaciones en segundo plano en equipos como:

- Intel Core i7-6700 (4 núcleos / 8 hilos).
- 16 GB DDR4-2133.
- AMD Radeon RX 580 8 GB.
- Windows 11 Pro x64.

El hardware anterior es el equipo de referencia del proyecto, no un requisito rígido.

> **Estado actual: MVP de diagnóstico (v0.1.0).** Esta versión mide e informa; todavía no aplica optimizaciones. No promete FPS adicionales ni modifica Windows. Primero necesitamos una línea base repetible y saber qué consume recursos realmente.

## Objetivos

1. Cuantificar el consumo de CPU y memoria de procesos durante una ventana de muestreo.
2. Inventariar CPU, RAM, módulos de memoria, GPU, unidades, plan de energía y entradas comunes de inicio.
3. Identificar señales que merecen revisión sin tratar una única captura como diagnóstico definitivo.
4. Comparar mediciones antes/después de cambios manuales.
5. Añadir más adelante ajustes selectivos, reversibles y probados, sin desactivar servicios de Windows a ciegas.

## Principios de seguridad

- **Solo lectura en v0.1.0:** no cambia servicios, registro, plan de energía, tareas programadas ni procesos.
- No desactiva Microsoft Defender, Windows Update, Firewall, servicios de audio/red, controladores, telemetría esencial ni componentes de seguridad.
- No elimina archivos temporales ni limpia el registro.
- No desactiva el archivo de paginación.
- No cambia prioridad, afinidad, temporizadores, HPET, BCD, HAGS, Game Mode ni parámetros de Radeon.
- No instala controladores, aplicaciones ni dependencias externas.
- Los reportes pueden contener nombres de procesos, rutas y comandos de inicio. No los publiques sin revisarlos y ocultar datos personales.

## Requisitos

- Windows 11 o Windows 10 x64.
- Windows PowerShell 5.1 o PowerShell 7.
- CIM/WMI operativo.
- No requiere módulos externos.
- La auditoría funciona normalmente sin elevación. Si tu política local restringe CIM/WMI, ejecuta la terminal como administrador solo para diagnosticar ese bloqueo.

## Uso

Abre PowerShell en la carpeta del proyecto.

### 1. Auditoría de solo lectura

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
.\LegacyWin.ps1 -Mode Audit
```

Se genera una carpeta `reports` con:

- `LegacyWin-Audit-*.json`: inventario, muestra y recomendaciones.
- `LegacyWin-TopCPU-*.csv`: procesos con mayor CPU calculada durante la muestra.
- `LegacyWin-TopMemory-*.csv`: procesos con mayor memoria residente/privada.
- `LegacyWin-Startup-*.csv`: entradas comunes de inicio encontradas.

### 2. Monitorización durante cinco minutos

```powershell
.\LegacyWin.ps1 -Mode Monitor -DurationSeconds 300 -IntervalSeconds 5
```

Se crea un CSV con carga de CPU, memoria usada, memoria disponible y cantidad de procesos. Puedes ajustar la duración y el intervalo.

### 3. Cambiar la carpeta de salida

```powershell
.\LegacyWin.ps1 -Mode Audit -OutputDirectory 'D:\LegacyWinReports'
```

## Cómo tomar una línea base útil

1. Reinicia Windows y espera unos minutos a que termine la actividad de inicio.
2. No abras juegos, navegadores ni editores durante la primera captura de reposo.
3. Ejecuta `-Mode Audit` y después `-Mode Monitor -DurationSeconds 300`.
4. Repite una segunda captura en tu carga real: juego, Discord, FL Studio o edición.
5. Compara las capturas tomadas bajo condiciones similares. Anota qué aplicaciones estaban abiertas y si el equipo estaba actualizando o indexando.

La lectura de CPU de `Win32_Processor.LoadPercentage` es una muestra WMI, no un registro de frecuencia por núcleo. Los porcentajes por proceso se calculan comparando el tiempo de CPU acumulado en una pequeña ventana y se normalizan respecto a los procesadores lógicos.

## Limitaciones conocidas

- La GPU se inventaría mediante `Win32_VideoController`. WMI no proporciona de forma fiable temperatura, potencia, uso 3D ni VRAM exacta para todos los controladores. `AdapterRAM` se conserva como dato reportado, pero se etiqueta como no concluyente.
- Las entradas de inicio provienen de ubicaciones comunes Run/RunOnce y carpetas Startup; no representan todos los mecanismos de inicio de Windows.
- Una captura aislada no demuestra que un equipo esté optimizado ni que un proceso sea innecesario.
- El proyecto no sustituye a LatencyMon, Windows Performance Recorder/Analyzer ni a las herramientas del fabricante para investigar DPC/ISR, GPU o almacenamiento a bajo nivel.

## Estructura

```text
LegacyWin11-ResourceLab/
├── .github/workflows/      # Pruebas automáticas en Windows
├── config/                 # Umbrales por defecto
├── docs/                   # Diseño, seguridad y hoja de ruta
├── src/                    # Módulo PowerShell
├── tests/                  # Pruebas sin dependencias externas
└── LegacyWin.ps1           # CLI
```

## Pruebas

En Windows PowerShell 5.1 o PowerShell 7:

```powershell
.\tests\Run-SmokeTests.ps1
```

Las pruebas verifican la sintaxis de los scripts y el motor de recomendaciones. La recopilación CIM y la monitorización real deben validarse en el equipo Windows de destino.

## Hoja de ruta

Consulta [docs/ROADMAP.md](docs/ROADMAP.md). Los futuros cambios de configuración deberán ser opcionales, con previsualización, copia de seguridad, reversión y pruebas de estabilidad.

## Licencia

MIT. Consulta [LICENSE](LICENSE).
