# Guion del video · S09 AP7 Andes Market

**Duración objetivo:** 7 minutos (rango permitido: 5–8 minutos).
**Formato:** grabación de pantalla con narración. Se recomienda 1080p, audio claro y el rostro en un recuadro pequeño si el docente lo exige.
**Regla de oro:** no mostrar contraseñas, el contenido del Secret, llaves de AWS ni el número completo de la cuenta. Usa una ventana de terminal con fuente grande (14–16 pt).

Antes de grabar deja listo:

- `kubectl` configurado contra el clúster `andes-eks-lucia-sanchez`.
- La URL del ALB copiada en el portapapeles.
- Una terminal en la raíz del repositorio y otra para el bucle de peticiones.
- El workflow de GitHub Actions abierto en otra pestaña.
- La consola de CloudWatch con el log group de la aplicación.

---

## 0:00 – 0:30 · Presentación

**En pantalla:** portada del informe o el README del repositorio.

**Narración sugerida:**

> Hola, soy Lucia Sanchez Miranda. Este es el proyecto S09 AP7 de Andes Market: una plataforma de tres capas desplegada en Amazon EKS con Terraform, manifiestos de Kubernetes, un Application Load Balancer, escalado automático con HPA y un pipeline de GitHub Actions que usa OIDC para autenticarse en AWS sin llaves estáticas. En los próximos minutos voy a mostrar la infraestructura, la aplicación funcionando, el escalado, un despliegue sin cortes con su rollback, el pipeline, los logs y la destrucción final.

## 0:30 – 1:20 · Arquitectura y repositorio

**En pantalla:** `docs/arquitectura.svg` abierto en el navegador y el árbol del repositorio.

**Comandos:**

```powershell
Get-ChildItem
Get-ChildItem infra
Get-ChildItem k8s/base
```

**Narración:**

> La VPC usa 10.0.0.0/16 con dos zonas de disponibilidad, dos subredes públicas y dos privadas. El ALB y el NAT Gateway están en las públicas; los nodos, los pods y PostgreSQL están en las privadas y salen a Internet por un único NAT Gateway. Terraform crea la VPC, el clúster EKS 1.37, el node group de dos t3.small, los repositorios ECR, los roles IRSA y el rol OIDC de GitHub Actions. Los manifiestos están en k8s/base y hay un overlay para probar gratis con kind. La aplicación tiene frontend Nginx, API Node.js y PostgreSQL con StatefulSet y un volumen EBS de 5 GiB.

## 1:20 – 2:10 · Infraestructura y nodos

**En pantalla:** terminal con los comandos y luego la consola de EKS.

**Comandos:**

```powershell
cd infra
terraform output
terraform output -raw configure_kubectl_command
cd ..
kubectl get nodes -o wide
kubectl get namespaces
```

**Narración:**

> La infraestructura ya está aplicada. Terraform muestra el nombre del clúster, el endpoint, la VPC, las subredes y el ARN del rol que usa GitHub Actions. Con `kubectl get nodes -o wide` se ven dos nodos en estado Ready, con IPs privadas 10.0.1.x y 10.0.2.x, sin IP pública. El clúster corre Kubernetes 1.37, que tiene soporte estándar vigente. En la consola de EKS se observa el clúster activo y el node group con mínimo uno y máximo tres nodos.

**Evidencia para el informe:** `fase2-nodes.png`, `fase2-cluster.png`.

## 2:10 – 2:50 · Imágenes y addons

**En pantalla:** consola de ECR y pods de `kube-system`.

**Comandos:**

```powershell
aws ecr describe-images --repository-name andes-market-api --query "imageDetails[].imageTags" --output table
kubectl get pods -n kube-system
kubectl top nodes
kubectl get storageclass
```

**Narración:**

> Las imágenes se publicaron con etiquetas de versión, no con latest. ECR tiene activado el escaneo al subir y la inmutabilidad de tags. En kube-system están metrics-server, el AWS Load Balancer Controller, el driver EBS CSI y el agente de CloudWatch. `kubectl top nodes` confirma que metrics-server entrega métricas, que es un requisito para que el HPA funcione. La StorageClass gp3 usa el driver EBS CSI y aprovisiona volúmenes cifrados.

**Evidencia:** `fase3-addons.png`, `fase3-top.png`, `fase4-ecr.png`.

## 2:50 – 3:40 · Aplicación y base de datos

**En pantalla:** pods, PVC y la aplicación en el navegador.

**Comandos:**

```powershell
kubectl -n andes-prod get all,hpa,pvc,ingress
kubectl -n andes-prod get secret db-credentials
```

**Narración:**

> Todo corre en el namespace andes-prod. Hay dos réplicas de la API, dos del frontend y un pod postgres-0. PostgreSQL usa un StatefulSet con un PVC de 5 GiB que está en estado Bound; ese volumen es un EBS gp3. La contraseña vive en el Secret db-credentials, creado con un script y fuera de Git. Ahora abro la URL del ALB.

**En pantalla:** abrir `http://<ALB>/`, agregar un producto y refrescar.

**Narración:**

> El ALB enruta la raíz al frontend y /api a la API. Agrego un producto desde el formulario; el POST llega a la API, la API escribe en PostgreSQL y el GET posterior muestra el producto. Esto demuestra que las tres capas están conectadas.

**Evidencia:** `fase5-pods.png`, `fase5-producto.png`, `fase6-alb.png`.

## 3:40 – 4:35 · Escalado con HPA y prueba de carga

**En pantalla:** terminal 1 con el HPA en seguimiento; terminal 2 ejecutando k6.

**Comandos:**

```powershell
# Terminal 1
kubectl -n andes-prod get hpa api -w

# Terminal 2
$env:BASE_URL = "http://<ALB>"
k6 run load-test/products.js
```

**Narración:**

> El HPA escala la API de dos a seis réplicas cuando la CPU promedio supera el 60 %. Durante tres minutos, k6 genera 30 usuarios virtuales contra GET /api/products. En la terminal se ve cómo el consumo sube por encima del objetivo, el HPA crea réplicas adicionales y luego, después de la ventana de estabilización, vuelve a dos. El Deployment declara requests de CPU; sin ese request el HPA mostraría unknown y no podría calcular el porcentaje.

**Evidencia:** `fase7-hpa.png`, `fase7-k6.png`.

**Si el HPA no llega a escalar:** aumenta la carga o ejecuta dos instancias de k6; no inventes la captura. Muestra `kubectl describe hpa api` con los eventos `SuccessfulRescale`.

## 4:35 – 5:45 · Actualización sin cortes, fallo y rollback

**En pantalla:** terminal 1 con el bucle; terminal 2 con el despliegue.

**Comandos:**

```powershell
# Terminal 1
.\load-test\rollout-loop.ps1 -BaseUrl http://<ALB> -DurationSeconds 300

# Terminal 2
.\scripts\build-push.ps1 -Tag v1.1.0
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.1.0
kubectl -n andes-prod set env deployment/api APP_VERSION=v1.1.0
kubectl -n andes-prod annotate deployment/api kubernetes.io/change-cause="Demo v1.1.0" --overwrite
kubectl -n andes-prod rollout status deployment/api
```

**Narración:**

> La estrategia es RollingUpdate con maxUnavailable cero y maxSurge uno: Kubernetes crea un pod nuevo antes de retirar uno viejo. Mientras se actualiza, un bucle hace peticiones cada medio segundo y muestra que no hay errores. La versión se puede ver en /api/version y en la cabecera del frontend.

**En pantalla:** forzar el fallo y diagnosticar.

```powershell
kubectl -n andes-prod set image deployment/api api=<ECR>/andes-market-api:v1.2.0
kubectl -n andes-prod rollout status deployment/api --timeout=60s
kubectl -n andes-prod get pods
kubectl -n andes-prod describe pod <pod-con-error>
kubectl -n andes-prod rollout undo deployment/api
kubectl -n andes-prod rollout history deployment/api
```

**Narración:**

> Ahora despliego a propósito la etiqueta v1.2.0, que no existe en ECR. El pod nuevo queda en ErrImagePull, pero los pods sanos siguen atendiendo porque maxUnavailable es cero; el bucle no registra errores. Diagnostico con describe y logs, y revierto con rollout undo. La revisión anterior vuelve a estar disponible sin afectar a los usuarios.

**Evidencia:** `fase8-rollout.png`, `fase8-error.png`, `fase8-history.png`.

## 5:45 – 6:35 · CI/CD con OIDC y observabilidad

**En pantalla:** GitHub Actions, pestaña del workflow en verde; luego CloudWatch.

**Narración:**

> El workflow se dispara con un push a main que toque apps/api. No usa llaves: pide un token OIDC a GitHub, asume el rol AWS_ROLE_ARN y recibe credenciales temporales. El rol solo tiene AmazonEKSEditPolicy sobre el namespace andes-prod, así que no puede administrar el clúster ni otros namespaces. El pipeline construye la imagen, la publica en ECR con un tag único y ejecuta kubectl set image y rollout status. Los logs de la API son JSON y llegan a CloudWatch con Container Insights; el plano de control de EKS también envía sus logs.

**Comandos:**

```powershell
aws logs tail /aws/containerinsights/andes-eks-lucia-sanchez/application --follow
aws logs tail /aws/eks/andes-eks-lucia-sanchez/cluster --follow
```

**Evidencia:** `fase9-pipeline.png`, `fase9-cloudwatch.png`.

## 6:35 – 7:00 · Preguntas de comprensión

**En pantalla:** el informe en la sección 4, o un resumen de una línea por pregunta.

**Narración:**

> Respondo las seis preguntas en el informe. En resumen: los nodos van en subredes privadas y el NAT permite la salida sin exponerlos; el HPA necesita requests de CPU para calcular el porcentaje; borrar postgres-0 no pierde datos porque el StatefulSet reutiliza el PVC; readiness saca al pod del balanceador sin reiniciarlo y liveness reinicia el contenedor; IRSA y OIDC evitan llaves de larga duración; y el ambiente cuesta alrededor de 160 a 170 dólares al mes encendido 24/7, por lo que se destruye al terminar o se usa Spot y menos horas.

## 7:00 – 7:30 · Destrucción y cierre

**En pantalla:** ejecución de la limpieza y verificación.

```powershell
kubectl -n andes-prod delete ingress andes-market
.\scripts\destroy-check.ps1
```

**Narración:**

> Al terminar, elimino el Ingress para que el controlador borre el ALB, ejecuto terraform destroy y verifico que no queden ALB, NAT Gateways ni volúmenes EBS huérfanos. También reviso el presupuesto de AWS. Con esto cierro la práctica: infraestructura reproducible, aplicación de tres capas, escalado, despliegue sin cortes, pipeline seguro y limpieza completa.

---

## Lista de comprobación antes de subir el video

- [ ] Duración entre 5 y 8 minutos.
- [ ] Se ve el nombre del estudiante al inicio.
- [ ] Se muestra el ALB con la aplicación y un POST/GET real.
- [ ] Se muestra el HPA con el cambio de réplicas y k6.
- [ ] Se muestra el rolling update sin errores y el rollback.
- [ ] Se muestra el workflow de GitHub Actions en verde.
- [ ] Se muestra CloudWatch con logs de la API.
- [ ] Se muestra la destrucción y la verificación de recursos huérfanos.
- [ ] No se muestran contraseñas, Secrets ni llaves de AWS.
- [ ] El enlace queda en el README y en el informe.
