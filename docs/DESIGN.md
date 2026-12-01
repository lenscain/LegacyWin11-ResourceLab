# Diseño técnico

## Flujo de datos

1. `LegacyWin.ps1` valida parámetros y selecciona `Audit` o `Monitor`.
2. `LegacyWin.Core.psm1` recopila datos del sistema mediante CIM/WMI, `Get-Process` y `powercfg /getactivescheme`.
3. El motor de recomendaciones aplica umbrales configurables y genera acciones manuales sugeridas.
4. La CLI exporta JSON/CSV para permitir comparaciones.

## Métricas

| Métrica | Fuente | Interpretación |
|---|---|---|
| CPU total | `Win32_Processor.LoadPercentage` | Muestra agregada WMI; no equivale a un perfil por núcleo |
| CPU por proceso | Diferencia de `Process.CPU` entre dos lecturas | Porcentaje normalizado sobre procesadores lógicos durante la ventana |
| RAM disponible/usada | `Win32_OperatingSystem` | Fotografía de memoria física visible para Windows |
| Working Set | `Get-Process.WorkingSet64` | Memoria residente atribuida al proceso |
| Private Memory | `Get-Process.PrivateMemorySize64` | Memoria privada del proceso; no debe sumarse como si fuera RAM libre |
| Inicio | Registro Run/RunOnce y carpetas Startup | Inventario parcial; no decide automáticamente qué deshabilitar |
| GPU | `Win32_VideoController` | Nombre y versión de controlador; telemetría de carga no garantizada |

## Criterios de diseño

- Compatibilidad objetivo: Windows PowerShell 5.1 y PowerShell 7.
- Sin dependencias de terceros en tiempo de ejecución.
- No elevar privilegios por defecto.
- Separar medición y futura aplicación de cambios.
- Generar artefactos fáciles de comparar y compartir tras revisar privacidad.

## Umbrales iniciales

Los umbrales son banderas de revisión, no límites universales ni afirmaciones de que Windows esté funcionando mal:

- CPU total igual o superior al 30% en la muestra.
- Memoria usada igual o superior al 85%, o menos de 1536 MB disponibles.
- Más de ocho entradas detectadas en ubicaciones comunes de inicio.
- Menos del 15% libre en una unidad fija.

Antes de cambiar umbrales se deben recopilar varias mediciones del mismo equipo y cargas representativas.
