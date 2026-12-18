# Doble Sentido — Catálogo + Panel de gestión

```
index.html          Catálogo público (clientes)
admin/index.html    Panel privado → tu-dominio.com/admin
config.js           URL y anon key de Supabase
schema.sql          Base de datos + reglas de seguridad (RLS)
assets/             Logos y estilos
```

## Cómo funciona la seguridad
- Los clientes solo pueden **leer** productos y **crear pedidos** mediante la función `create_order`, que toma precios y stock de la base de datos (nadie puede inventar un precio desde el navegador).
- Inventario, pedidos, inversores, comisiones y ajustes solo los puede **leer o escribir** un usuario que esté en la tabla `admins` (reglas RLS). La clave `anon` de `config.js` es pública por diseño; no da acceso a nada protegido.
- Confirmar un pedido (`confirm_order`) solo funciona para admins y descuenta el stock de forma atómica.
- **Nunca** pongas la `service_role key` en ningún archivo.

## Puesta en marcha (≈15 min, gratis)
1. Crea una cuenta en supabase.com → **New project**.
2. **SQL Editor** → pega todo `schema.sql` → *Run*.
3. **Authentication → Providers → Email**: desactiva *Allow new users to sign up*. Luego **Authentication → Users → Add user** con tu correo y una contraseña larga.
4. En el SQL Editor ejecuta (con tu correo):
   `insert into admins(user_id) select id from auth.users where email='tucorreo@ejemplo.com';`
5. **Project Settings → API**: copia *Project URL* y la clave *anon public* en `config.js`.
6. Publica la carpeta completa en **Cloudflare Pages** (Workers & Pages → Create → Pages → *Upload assets*). El panel quedará en `/admin`.
7. Entra a `/admin`, ve a *WhatsApp & Pagos* y cambia el número de WhatsApp.

## Notas
- Para más socios con acceso al panel, créales usuario y agrégalos a `admins`.
- Si recibes pedidos falsos, actívale CAPTCHA a Supabase Auth/Edge o pídeme añadir un límite por pedido.
- Las fotos de producto aún usan el isotipo; se pueden añadir columnas e imágenes con Supabase Storage.
