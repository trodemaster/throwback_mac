# Changes - Adopting macsl Lima Pattern

## Date
January 11, 2026

## Summary
Updated throwback.yaml and all related scripts to follow the macsl/lima.yaml reference implementation pattern.

## Key Changes

### 1. Lima Configuration (throwback.yaml)

#### Mount Paths
**Before:**
```yaml
mounts:
- location: "/Users/blake/Developer/throwback_mac"
  mountPoint: "/mnt/throwback_mac"
  writable: true
```

**After:**
```yaml
mounts:
- location: "{{.Home}}/Developer/throwback_mac"
  writable: true
```

**Effect:** Uses Lima template variable `{{.Home}}` and default mount path `/home/blake.linux/Developer/throwback_mac`

#### Port Forwarding
**Added:**
```yaml
portForwards:
- guestPortRange: [1000, 65535]
  hostIP: 0.0.0.0
```

**Effect:** Forwards all common service ports (including jrouter's 9459 monitoring port) from guest to host

#### Host Resolver
**Added:**
```yaml
hostResolver:
  hosts:
    host.docker.internal: host.lima.internal
```

**Effect:** Matches macsl configuration for Docker compatibility

#### Provision Order
**Changed:** Moved hostname fix to first provision step (matches macsl pattern)

#### Welcome Message
**Added:** Custom message displayed after VM creation with service info and URLs

### 2. Path Updates

All paths changed from `/mnt/throwback_mac` to `/home/blake.linux/Developer/throwback_mac`:

**Updated Files:**
- `scripts/install_netatalk.sh` - Config symlinks and files directory
- `scripts/install_jrouter.sh` - Service file path
- `scripts/setup_network.sh` - Promiscuous mode script path
- `config/afp.conf` - AFP share path
- `config/atalkd.service` - Config file path
- `config/netatalk.service` - Config file path
- `config/jrouter.service` - Config file path

### 3. Provision Scripts

**Updated paths in throwback.yaml:**
- User mode build script: `cd {{.Home}}/Developer/throwback_mac`
- System mode install script: `cd /home/blake.linux/Developer/throwback_mac`

## Benefits

1. **Consistency** - Matches established macsl Lima VM pattern
2. **Port Forwarding** - All services accessible from host (jrouter monitoring, AFP, etc.)
3. **Template Variables** - More portable using `{{.Home}}` instead of hardcoded paths
4. **Standard Mount Points** - Uses Lima's default mount structure
5. **Better UX** - Welcome message with connection info

## Testing Required

After these changes, test:
- [ ] VM creates successfully with new paths
- [ ] Services find config files at new locations
- [ ] AFP share at new path works
- [ ] jrouter monitoring accessible at http://localhost:9459/status
- [ ] Port forwarding works for all services

## Compatibility

- **Ubuntu Version:** Unchanged (Questing 25.10)
- **SSH Port:** Unchanged (6207)
- **socket_vmnet:** Unchanged (dual interfaces)
- **Service Configuration:** Paths updated but functionality unchanged

## Files Modified

1. `throwback.yaml` - Lima VM configuration
2. `scripts/install_netatalk.sh` - Path updates
3. `scripts/install_jrouter.sh` - Path updates
4. `scripts/setup_network.sh` - Path updates
5. `config/afp.conf` - Share path
6. `config/atalkd.service` - Config path
7. `config/netatalk.service` - Config path
8. `config/jrouter.service` - Config path

## Next Steps

1. Clean up any existing VM: `make clean`
2. Recreate with new config: `make`
3. Verify all paths work correctly
4. Test service accessibility from host
