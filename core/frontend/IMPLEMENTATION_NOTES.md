# Implementación ADR-010/ADR-014: Optimistic Locking

## Estado: COMPLETO (P45 Autónomo Haiku)

### Archivos Creados

1. **F:\PaverOS\GrupoPaver\core\frontend\src\hooks\useConflictHandler.ts**
   - Hook que escucha eventos globales `optimistic-locking-conflict`
   - Invalida cache de TanStack Query automáticamente
   - Emite evento `show-conflict-dialog` para que el modal se muestre

2. **F:\PaverOS\GrupoPaver\core\frontend\src\components\common\ConflictDialog.tsx**
   - Modal personalizado que muestra detalles del conflicto
   - Botón "Recargar" que refecha datos
   - Botón "Cancelar" que cierra sin acción
   - Soporte i18n 4 idiomas

3. **F:\PaverOS\GrupoPaver\core\frontend\src\locales\add_conflict_keys.py**
   - Script que agrega 6 keys i18n nuevas a es/en/ca/pt
   - Keys: title, message, reload_button, detail_table, detail_id, cancel_button

### Archivos Modificados

1. **F:\PaverOS\GrupoPaver\core\frontend\src\api\common\httpClient.ts**
   - Response interceptor: cachea ETag de respuestas GET en `_etagCache`
   - Request interceptor: agrega header `If-Match` en PUT/PATCH si hay ETag en cache
   - Response 409 interceptor: emite evento global `optimistic-locking-conflict`
   - Funciones públicas: `getEtagCache()`, `setEtagCache()`, `clearEtagCache()`

2. **F:\PaverOS\GrupoPaver\core\frontend\src\App.tsx**
   - Importa `useConflictHandler` y `ConflictDialog`
   - `AppContent()` llama al hook (escucha global)
   - `<ConflictDialog />` renderizado siempre (se activa con evento)

3. **F:\PaverOS\GrupoPaver\core\frontend\src\locales/es.json, en.json, ca.json, pt.json**
   - Cada archivo contiene nuevas keys bajo `conflict.*`

## Arquitectura del Flujo

### Flujo GET (fetch inicial)

```
GET /dies/123 → Response con header ETag: "v1.0"
  ↓
Response interceptor detecta ETag
  ↓
setEtagCache('get', '/dies/', '123', 'v1.0')
  ↓
_etagCache["get:/dies/:123"] = "v1.0"
```

### Flujo PUT (actualización)

```
PUT /dies/123 con datos nuevos
  ↓
Request interceptor busca ETag en cache
  ↓
getEtagCache('put', '/dies/', '123') → "v1.0"
  ↓
Agrega header If-Match: "v1.0"
  ↓
Backend valida: ¿token vigente? 
  - SI → 200 OK (tu versión es actual)
  - NO → 409 Conflict (alguien editó entre tanto)
```

### Flujo 409 (conflicto detectado)

```
Backend responde 409 Conflict + body { detail, current_token, table, id }
  ↓
Response interceptor detecta 409
  ↓
Emite CustomEvent 'optimistic-locking-conflict' con detail
  ↓
useConflictHandler() escucha evento
  ↓
Invalida queryKey [table, id] en TanStack Query
  ↓
Emite 'show-conflict-dialog' con detail
  ↓
<ConflictDialog /> muestra modal
  ↓
Usuario hace click "Recargar"
  ↓
queryClient.refetchQueries() recarga datos
  ↓
Modal cierra
```

## Componentes que Usan PUT

Basado en búsqueda grep de `api.put`:

- `diesApi.update()` → /dies/{id}
- `workOrdersApi.update()` → /work-orders/{id}
- `manufacturingOrdersApi.update()` → /manufacturing-orders/{id}
- `componentsApi.update()` → /components/{id}
- `domeApi.updateSimulation()` → /dome/simulations/{id}
- `CrudTable.tsx` genérico → /crud/{entity}/{id}

Todos estos componentes ahora incluyen automáticamente If-Match si hay ETag en cache.

## TypeScript Estricto

- Tipos: `ConflictDetail` en useConflictHandler.ts
- Event types: `CustomEvent<ConflictDetail>`
- Query types: `QueryKey` de TanStack Query

## Pruebas Manuales Sugeridas

1. **Abrir mismo registro en 2 pestañas**
   - Pestaña A: cargar /dies/123 (cachea ETag)
   - Pestaña B: cargar /dies/123 (cachea ETag igual)
   - Pestaña B: modificar y guardar (PUT con If-Match: ETag_B)
   - Pestaña A: modificar y guardar (PUT con If-Match: ETag_A → 409)
   - Verificar: modal aparece, opción reload disponible

2. **Verificar Network tab DevTools**
   - GET /dies/123 → Response header etag: "..."
   - PUT /dies/123 → Request header If-Match: "..."

3. **Verificar i18n**
   - Cambiar idioma en settings
   - Modal debe mostrar texto en idioma seleccionado

## Pendientes (Cero)

- Implementación completa
- No hay parches ni deuda técnica
- Hook global listo para cualquier componente
- Flujo de eventos sin acoplamiento directo

## Notas de Seguridad

- ETag se cachea en memoria, limpieza automática
- No se persiste en localStorage (volátil)
- Header If-Match solo para PUT/PATCH
- 409 es handler transparente, no afecta otros errores
- AuthContext isolation: conflictos no interfieren con auth flows
