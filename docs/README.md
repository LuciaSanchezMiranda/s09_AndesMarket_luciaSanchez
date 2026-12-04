# Documentación y evidencias

| Archivo | Contenido |
|---|---|
| `informe.md` | Informe editable: 9 fases, 6 respuestas, costos y conclusiones |
| `informe.pdf` | Entregable final generado desde `informe.md` (máximo 12 páginas) |
| `arquitectura.svg` | Diagrama de arquitectura usado en el README y el informe |
| `guion-video.md` | Guion minuto a minuto del video de 5–8 minutos |
| `checklist-evidencias.md` | Qué capturar en cada fase y cómo elegir las 8 imágenes del PDF |
| `evidencias/` | Capturas propias de la ejecución real en AWS |
| `evidencias/completas/` | Capturas adicionales que no se imprimen en el PDF |
| `build-pdf.py` | Convierte `informe.md` en HTML y luego en PDF con Edge o Chrome |
| `build-pdf.ps1` | Atajo de PowerShell para generar `informe.pdf` |

## Generar el PDF

Requisitos: Python 3.9+, `pip install markdown pypdf` y Microsoft Edge o Google Chrome.

```powershell
python -m pip install markdown pypdf
.\docs\build-pdf.ps1
```

El script imprime el número de páginas y avisa si superas 12. Para cambiar
cuántas capturas del anexo se incluyen:

```powershell
python docs\build-pdf.py --max-evidence 6
```

Si Edge está en una ruta distinta, define `EDGE_PATH`:

```powershell
$env:EDGE_PATH = "C:\ruta\a\msedge.exe"
```

## Antes de entregar

1. Reemplaza `<CÓDIGO>`, `<DOCENTE>` y `<ENLACE_AL_VIDEO>` en la portada de `informe.md`.
2. Guarda las capturas con los nombres de `checklist-evidencias.md`.
3. Deja máximo 8 imágenes en `docs/evidencias/` y mueve el resto a `completas/`.
4. Regenera el PDF y confirma que tiene 12 páginas o menos.
5. Publica el video y agrega el enlace también en el README.

No incluyas contraseñas, Secrets, llaves de AWS, `.tfstate` ni el archivo
`terraform.tfvars` en Git.
