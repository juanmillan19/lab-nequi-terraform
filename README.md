# Laboratorio Nequi en AWS con Terraform

Despliegue de una versión reducida de la arquitectura propuesta en el proyecto final de **Infraestructura de TI** (Universidad Católica de Colombia): *Diseño de una infraestructura híbrida y multi-cloud para Nequi*.

Con Terraform se crean tres máquinas en dos zonas de disponibilidad de `us-east-1`, que trabajan en cadena:

```
Internet --(80)--> web (Nginx, us-east-1a)
                    --(8000)--> api (FastAPI, us-east-1b)
                                  --(5432)--> db (PostgreSQL, us-east-1a)
```

En la arquitectura completa, el nodo web representa la capa de balanceo, la API los microservicios y la base de datos el libro mayor. El laboratorio no incluye la parte multi-cloud ni los sitios de colocación.

## Qué se crea

| Recurso | Detalle |
|---|---|
| VPC | `10.60.0.0/16` |
| Subred A | `10.60.1.0/24` en `us-east-1a` (web y db) |
| Subred B | `10.60.2.0/24` en `us-east-1b` (api) |
| Internet Gateway y tabla de rutas | Salida a Internet para las dos subredes |
| Grupos de seguridad | `sg-web` (80 desde Internet), `sg-api` (8000 solo desde web), `sg-db` (5432 solo desde api) |
| Instancias | 3 × `t3.micro` con Amazon Linux 2023 |

En total son 13 recursos.

## Estructura del repositorio

```
.
├── main.tf          # Red, seguridad, instancias y salidas
├── scripts/
│   ├── db.sh        # Instala PostgreSQL, crea la base nequidb y la tabla cuentas
│   ├── api.sh       # Instala FastAPI con las rutas /health y /cuentas
│   └── web.sh       # Instala Nginx como proxy hacia la API
└── docs/
    └── comandos.txt # Comandos del montaje en orden
```

Terraform inyecta las IP privadas en los scripts: la API recibe la IP de la base de datos y la web recibe la IP de la API. Por eso el orden de creación es db, api y web, y Terraform lo calcula solo.

## Requisitos

- Una cuenta de AWS con permisos sobre EC2 y VPC
- Terraform 1.9 o superior (se probó con 1.9.8)
- AWS CloudShell, o la AWS CLI configurada en tu equipo

## Despliegue

```bash
git clone <url-de-este-repo>
cd <carpeta-del-repo>

terraform init
terraform plan      # debe mostrar 13 recursos por crear
terraform apply     # escribir yes
```

Al terminar, Terraform muestra la IP privada de la api, la IP privada de la db y la URL pública del nodo web.

Las máquinas tardan entre 2 y 4 minutos en instalar sus programas. Para esperar sin repetir comandos:

```bash
WEB=$(terraform output -raw web_url)
until curl -s -f $WEB/health > /dev/null; do echo "esperando..."; sleep 20; done; echo "LISTO"
```

## Pruebas

```bash
curl $WEB/health; echo
# {"status":"ok","servicio":"api","zona":"us-east-1b"}

curl $WEB/cuentas; echo
# {"db_host":"10.60.1.x","cuentas":[{"id":1,...},{"id":2,...}]}
```

La primera respuesta muestra que la petición entró por la web (zona 1a) y la contestó la API (zona 1b). La segunda recorre la cadena completa hasta PostgreSQL y vuelve.

## Evidencias con la CLI

```bash
# Instancias con zona, IP privada y hora de lanzamiento
aws ec2 describe-instances --filters "Name=tag:Name,Values=lab-nequi-*" "Name=instance-state-name,Values=running" --query "Reservations[].Instances[].[Tags[?Key=='Name']|[0].Value,Placement.AvailabilityZone,PrivateIpAddress,LaunchTime]" --output table

# Grupos de seguridad con puerto y origen
aws ec2 describe-security-groups --filters "Name=group-name,Values=lab-nequi-*" --query "SecurityGroups[].[GroupName,IpPermissions[0].FromPort,IpPermissions[0].IpRanges[0].CidrIp,IpPermissions[0].UserIdGroupPairs[0].GroupId]" --output table

# Subredes por zona
aws ec2 describe-subnets --filters "Name=tag:Name,Values=lab-nequi-*" --query "Subnets[].[Tags[?Key=='Name']|[0].Value,CidrBlock,AvailabilityZone]" --output table
```

## Destruir el entorno

```bash
terraform destroy   # escribir yes
```

Así se eliminan los 13 recursos y no queda gasto. El laboratorio cuesta unos USD 0,05 por hora mientras está encendido.

## Limitaciones

- Una sola región y un solo proveedor.
- Los nodos tienen IP pública para poder instalar paquetes. En producción irían en subredes privadas con salida controlada.
- La contraseña de la base de datos es de prueba y está en el script. En producción se tomaría de un gestor de secretos.
- No hay réplica de la base de datos: el laboratorio demuestra la comunicación entre servicios y zonas, no la alta disponibilidad.
- El estado de Terraform queda local. En producción iría en un backend remoto cifrado y con bloqueo.

## Autores

- Juan Sebastián Millán Galindo
- Nicolás Torres Acosta
- Juan Sebastián Jiménez Villegas

Infraestructura de TI (Sistemas Distribuidos), Universidad Católica de Colombia. Docente: Ing. Solangie Garavito.
