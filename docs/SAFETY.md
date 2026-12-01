# Política de seguridad y reversibilidad

## Estado de la versión 0.1.0

La versión inicial es de solo lectura. No existe una función de aplicar o revertir cambios porque aún no se ha validado qué ajustes benefician a qué cargas de trabajo.

## Cambios prohibidos por defecto

No se implementarán como “optimización” universal:

- Deshabilitar servicios del sistema por listas genéricas.
- Desactivar Defender, Firewall, Windows Update o mecanismos de seguridad.
- Desactivar el archivo de paginación o forzar tamaños arbitrarios.
- Forzar HPET/TSC, editar BCD o temporizadores sin prueba reproducible.
- Desactivar núcleos, SMT/Hyper-Threading, estados C o SpeedStep indiscriminadamente.
- Cambiar prioridades/afinidades globales para todos los procesos.
- Aplicar ajustes GPU/VRAM/voltaje de forma automática.

## Requisitos para una futura optimización

Cada ajuste debe tener:

1. Identificación concreta del problema que intenta resolver.
2. Evidencia de una línea base reproducible.
3. Alcance acotado y comprobación de compatibilidad.
4. Modo de previsualización antes de aplicar.
5. Copia exacta del valor anterior y registro local del cambio.
6. Función de reversión probada.
7. Prueba posterior con la misma carga y criterio de éxito medible.
8. Posibilidad de omitir el ajuste sin afectar el resto del programa.

El objetivo es optimizar según el uso real, no maximizar la cantidad de cambios aplicados.
