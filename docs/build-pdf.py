#!/usr/bin/env python3
"""Genera docs/informe.pdf a partir de docs/informe.md.

Requisitos:
  - Python 3.9 o superior
  - pip install markdown pypdf
  - Microsoft Edge o Google Chrome instalado

Uso:
  python docs/build-pdf.py
  python docs/build-pdf.py --input docs/informe.md --output docs/informe.pdf
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

try:
    import markdown
except ImportError as exc:  # pragma: no cover - mensaje para el usuario
    sys.exit("Falta el paquete 'markdown'. Instálalo con: python -m pip install markdown")

DOCS_DIR = Path(__file__).resolve().parent

CSS = """
@page {
  size: A4;
  margin: 13mm 12mm 14mm 12mm;
}

* { box-sizing: border-box; }

html { -webkit-print-color-adjust: exact; print-color-adjust: exact; }

body {
  margin: 0;
  color: #1d2733;
  background: #ffffff;
  font-family: "Segoe UI", Calibri, Arial, sans-serif;
  font-size: 9.5pt;
  line-height: 1.38;
}

h1, h2, h3, h4 { color: #173b35; page-break-after: avoid; }
h1 { font-size: 22pt; margin: 0 0 4mm; }
h2 {
  font-size: 14pt;
  margin: 6mm 0 2.4mm;
  padding-bottom: 1.2mm;
  border-bottom: 2px solid #d9e7e2;
}
h3 { font-size: 11.2pt; margin: 4.2mm 0 1.6mm; color: #1c5fb8; }
h4 { font-size: 10pt; margin: 3mm 0 1.2mm; }

p { margin: 0 0 2.2mm; text-align: justify; }
strong { color: #10251f; }
a { color: #1c5fb8; text-decoration: none; }
ul, ol { margin: 0 0 2.4mm 5mm; padding: 0; }
li { margin-bottom: 0.9mm; }
hr { border: 0; border-top: 1px solid #dbe3ea; margin: 4mm 0; }

table {
  width: 100%;
  border-collapse: collapse;
  margin: 2mm 0 3.5mm;
  font-size: 8.4pt;
  page-break-inside: auto;
}
thead { display: table-header-group; }
tr { page-break-inside: avoid; }
th {
  background: #eaf7ef;
  color: #173b35;
  text-align: left;
  font-weight: 700;
  border: 1px solid #c9dcd4;
  padding: 1.6mm 2mm;
}
td {
  border: 1px solid #d9e2e8;
  padding: 1.5mm 2mm;
  vertical-align: top;
}
tbody tr:nth-child(even) { background: #f9fbfc; }

code {
  font-family: "Cascadia Mono", Consolas, "Courier New", monospace;
  font-size: 8.1pt;
  background: #eef2f6;
  color: #173b35;
  padding: 0.3mm 1mm;
  border-radius: 1mm;
}
pre {
  background: #0f1f1a;
  color: #e7f2ed;
  border-radius: 2mm;
  padding: 2.6mm 3mm;
  margin: 2mm 0 3mm;
  font-size: 7.9pt;
  line-height: 1.32;
  white-space: pre-wrap;
  word-break: break-word;
  page-break-inside: avoid;
}
pre code { background: transparent; color: inherit; padding: 0; font-size: inherit; }

blockquote {
  margin: 2.2mm 0 3mm;
  padding: 2.4mm 3mm;
  background: #fff8e8;
  border-left: 3.2px solid #f2a93b;
  color: #4a3a1d;
  font-size: 8.8pt;
  page-break-inside: avoid;
}
blockquote p:last-child { margin-bottom: 0; }

img { max-width: 100%; height: auto; }
figure { margin: 0 0 3mm; }
figcaption { font-size: 8pt; color: #5b6b7a; text-align: center; margin-top: 1mm; }

.cover {
  min-height: 245mm;
  display: flex;
  flex-direction: column;
  justify-content: center;
  padding: 0 10mm;
  page-break-after: always;
  border-top: 7px solid #27ae60;
  border-bottom: 7px solid #2f80ed;
}
.cover-eyebrow {
  font-size: 10pt;
  letter-spacing: 0.18em;
  text-transform: uppercase;
  color: #27ae60;
  font-weight: 700;
  margin-bottom: 5mm;
  text-align: left;
}
.cover h1 { font-size: 30pt; line-height: 1.12; margin-bottom: 5mm; }
.cover-sub { font-size: 14pt; color: #1c5fb8; margin-bottom: 10mm; text-align: left; }
.cover hr { width: 55mm; border-top: 3px solid #f2a93b; margin: 0 0 9mm 0; }
.cover p { font-size: 10.5pt; margin-bottom: 2mm; text-align: left; }

/* Las capturas se insertan con <img class="evidence"> */
.evidence {
  display: block;
  margin: 2mm auto 4mm;
  border: 1px solid #d9e2e8;
  border-radius: 2mm;
  page-break-inside: avoid;
}

.page-break { page-break-before: always; }
.tiny { font-size: 7.5pt; color: #5b6b7a; }

.evidence-grid {
  display: grid;
  grid-template-columns: 1fr 1fr;
  gap: 3mm;
  align-items: start;
}
.evidence-grid figure {
  margin: 0;
  padding: 1.6mm;
  border: 1px solid #d9e2e8;
  border-radius: 2mm;
  background: #fbfdfc;
  page-break-inside: avoid;
}
.evidence-grid img {
  display: block;
  width: 100%;
  max-height: 55mm;
  object-fit: contain;
  background: #ffffff;
}
.evidence-grid figcaption {
  font-size: 7.4pt;
  color: #425466;
  text-align: left;
  margin-top: 1.2mm;
  line-height: 1.25;
}

@media print {
  h2, h3 { break-after: avoid; }
  table, pre, blockquote, img { break-inside: avoid; }
}
"""


def find_browser() -> Path:
    """Devuelve el ejecutable de un navegador Chromium disponible."""
    candidates = [
        os.environ.get("EDGE_PATH", ""),
        r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
        r"C:\Program Files\Microsoft\Edge\Application\msedge.exe",
        os.environ.get("CHROME_PATH", ""),
        r"C:\Program Files\Google\Chrome\Application\chrome.exe",
        r"C:\Program Files (x86)\Google\Chrome\Application\chrome.exe",
        shutil.which("msedge") or "",
        shutil.which("google-chrome") or "",
        shutil.which("chromium") or "",
    ]
    for candidate in candidates:
        if candidate and Path(candidate).is_file():
            return Path(candidate)
    raise FileNotFoundError(
        "No se encontró Microsoft Edge ni Google Chrome. "
        "Define la variable de entorno EDGE_PATH con la ruta del ejecutable."
    )


EVIDENCE_CAPTIONS = {
    "fase1-plan": "Fase 1 · terraform plan y VPC",
    "fase1-vpc": "Fase 1 · VPC, subredes y NAT en la consola",
    "fase2-nodes": "Fase 2 · nodos Ready con IP privada",
    "fase2-cluster": "Fase 2 · clúster EKS 1.37 activo",
    "fase3-addons": "Fase 3 · addons en kube-system",
    "fase3-top": "Fase 3 · kubectl top nodes con métricas",
    "fase4-ecr": "Fase 4 · repositorios e imágenes en ECR",
    "fase5-pods": "Fase 5 · pods, PVC y StatefulSet",
    "fase5-producto": "Fase 5 · POST y GET de un producto",
    "fase6-alb": "Fase 6 · aplicación pública por el ALB",
    "fase6-ingress": "Fase 6 · Ingress con hostname del ALB",
    "fase7-hpa": "Fase 7 · HPA escalando durante la carga",
    "fase7-k6": "Fase 7 · resumen de la prueba k6",
    "fase8-rollout": "Fase 8 · rolling update sin errores",
    "fase8-error": "Fase 8 · fallo intencional ErrImagePull",
    "fase8-history": "Fase 8 · historial y rollback",
    "fase9-pipeline": "Fase 9 · workflow de GitHub Actions en verde",
    "fase9-cloudwatch": "Fase 9 · logs de la API en CloudWatch",
    "fase9-destroy": "Fase 9 · destroy sin recursos huérfanos",
    "q1-nat": "Pregunta 1 · NAT Gateway y nodos privados",
    "q2-hpa-sin-requests": "Pregunta 2 · HPA sin requests de CPU",
    "q3-pvc": "Pregunta 3 · datos intactos tras borrar postgres-0",
    "q4-probes": "Pregunta 4 · readiness y liveness",
    "q5-oidc": "Pregunta 5 · confianza OIDC sin llaves",
    "q6-costos": "Pregunta 6 · estimación de costos y presupuesto",
}


def build_evidence_html(docs_dir: Path, max_images: int) -> str:
    """Incluye las capturas de docs/evidencias en un anexo compacto."""
    if max_images <= 0:
        return ""

    evidence_dir = docs_dir / "evidencias"
    if not evidence_dir.is_dir():
        return ""

    images = sorted(
        path
        for path in evidence_dir.iterdir()
        if path.is_file() and path.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp"}
    )
    if not images:
        return ""

    selected = images[:max_images]
    figures = []
    for image in selected:
        caption = EVIDENCE_CAPTIONS.get(image.stem, image.stem.replace("-", " ").replace("_", " "))
        figures.append(
            f'<figure><img src="evidencias/{image.name}" alt="{caption}">'
            f"<figcaption>{caption}</figcaption></figure>"
        )

    omitted = ""
    if len(images) > len(selected):
        omitted = (
            f'<p class="tiny">Se incluyen {len(selected)} de {len(images)} capturas. '
            "Las restantes quedan en el repositorio, en docs/evidencias.</p>"
        )

    return (
        '<h2 class="page-break">Anexo · Evidencias de la ejecución</h2>\n'
        "<p>Capturas tomadas durante la ejecución real en AWS. Las imágenes "
        "completas y el detalle de cada fase están en el repositorio.</p>\n"
        f'<div class="evidence-grid">{"".join(figures)}</div>\n{omitted}\n'
    )


def build_html(markdown_path: Path, html_path: Path, max_images: int = 8) -> None:
    source = markdown_path.read_text(encoding="utf-8")
    body = markdown.markdown(
        source,
        extensions=[
            "tables",
            "fenced_code",
            "sane_lists",
            "attr_list",
            "md_in_html",
            "toc",
        ],
        output_format="html5",
    )
    body += build_evidence_html(markdown_path.parent, max_images)
    html = f"""<!doctype html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Informe S09 AP7 · Andes Market</title>
<style>{CSS}</style>
</head>
<body>
{body}
</body>
</html>
"""
    html_path.write_text(html, encoding="utf-8")


def print_pdf(browser: Path, html_path: Path, pdf_path: Path) -> None:
    pdf_path.parent.mkdir(parents=True, exist_ok=True)
    if pdf_path.exists():
        pdf_path.unlink()

    url = html_path.resolve().as_uri()
    profile = Path(tempfile.mkdtemp(prefix="andes-pdf-"))
    command = [
        str(browser),
        "--headless",
        "--disable-gpu",
        "--no-first-run",
        "--no-default-browser-check",
        "--disable-extensions",
        "--no-pdf-header-footer",
        "--run-all-compositor-stages-before-draw",
        "--virtual-time-budget=8000",
        f"--user-data-dir={profile}",
        f"--print-to-pdf={pdf_path.resolve()}",
        url,
    ]
    result = None
    try:
        result = subprocess.run(command, capture_output=True, text=True, timeout=180)
        # Algunas versiones de Edge lanzan el proceso en segundo plano y
        # terminan antes de escribir el archivo; esperamos hasta 30 segundos.
        for _ in range(60):
            if pdf_path.is_file() and pdf_path.stat().st_size > 0:
                break
            time.sleep(0.5)
    finally:
        shutil.rmtree(profile, ignore_errors=True)

    if not pdf_path.is_file() or pdf_path.stat().st_size == 0:
        detail = ""
        if result is not None:
            detail = f"\nSalida: {result.stdout}\nError: {result.stderr}"
        raise RuntimeError("El navegador no generó el PDF." + detail)


def count_pages(pdf_path: Path) -> int | None:
    try:
        from pypdf import PdfReader
    except ImportError:
        return None
    return len(PdfReader(str(pdf_path)).pages)


def main() -> int:
    parser = argparse.ArgumentParser(description="Genera el informe PDF de la práctica.")
    parser.add_argument("--input", default=str(DOCS_DIR / "informe.md"))
    parser.add_argument("--output", default=str(DOCS_DIR / "informe.pdf"))
    parser.add_argument(
        "--html-only",
        action="store_true",
        help="Solo genera el HTML, sin invocar al navegador.",
    )
    parser.add_argument(
        "--max-evidence",
        type=int,
        default=8,
        help="Máximo de capturas del anexo (por defecto 8, para no superar 12 páginas).",
    )
    args = parser.parse_args()

    markdown_path = Path(args.input).resolve()
    pdf_path = Path(args.output).resolve()
    html_path = markdown_path.with_suffix(".html")

    if not markdown_path.is_file():
        sys.exit(f"No existe el archivo de entrada: {markdown_path}")

    build_html(markdown_path, html_path, max_images=max(0, args.max_evidence))
    print(f"HTML generado: {html_path}")
    if args.html_only:
        return 0

    browser = find_browser()
    print(f"Navegador: {browser}")
    print_pdf(browser, html_path, pdf_path)
    print(f"PDF generado: {pdf_path}")

    pages = count_pages(pdf_path)
    if pages is not None:
        print(f"Páginas: {pages}")
        if pages > 12:
            print(
                "AVISO: el informe supera las 12 páginas. "
                "Reduce texto, imágenes o el tamaño de fuente antes de entregar.",
                file=sys.stderr,
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
