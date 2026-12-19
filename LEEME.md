# Asistente – cómo publicar versiones

Repositorio **público** con el código. Cada vez que subes una etiqueta `vX.Y.Z`, GitHub compila
`Asistente.exe` en un Windows suyo y lo publica en *Releases* de este mismo repositorio.
El `.exe` busca ahí las actualizaciones cada vez que se abre. No hace falta ninguna clave.

## Preparación (una sola vez, en PowerShell)

```powershell
winget install Git.Git GitHub.cli
# Cierra y vuelve a abrir PowerShell
git config --global user.name "Esteffan"
git config --global user.email "tu-correo@ejemplo.com"
gh auth login --scopes workflow
```

En la carpeta con estos archivos:

```powershell
git init -b main
git add .
git commit -m "Version inicial"
gh repo create Asistente --public --source . --push
```

## Publicar una versión

Con un número **mayor** que el anterior:

```powershell
git add .
git commit -m "Lo que cambiaste"
git push
git tag v1.0.1
git push origin v1.0.1
gh run watch
```

`gh run watch` muestra la compilación (2–3 minutos). Al terminar, el `.exe` está en *Releases*.
Quien lo tenga recibe la versión nueva **la próxima vez que lo abra** (con el juego abierto: `/reload`).

No hace falta tocar `## Version` del `.toc`: la pone GitHub a partir de la etiqueta.

## Primera entrega al administrador

Tras publicar `v1.0.0`:

```powershell
gh release download v1.0.0 --pattern Asistente.exe
```

Envíale ese `Asistente.exe` junto con `INSTRUCCIONES_ADMIN.txt`. A partir de ahí se actualiza solo.

## Si algo falla

- **`git push` rechazado por el archivo de `.github/workflows`:** falta el permiso `workflow`:
  `gh auth refresh -s workflow` y repite el push.
- **La compilación falla:** `gh run view --log-failed` muestra el error.
- **Etiqueta repetida:** cada versión necesita un número nuevo (no se puede reutilizar `v1.0.1`).

## Probar sin compilar (en tu PC)

`pip install mss` y `python lanzador.py`: instala el addon de esta carpeta y arranca el lector de
teclas (sin buscar actualizaciones, eso solo lo hace el .exe).
