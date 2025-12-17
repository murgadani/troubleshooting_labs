# Namespace Log Collection Script

A comprehensive script to retrieve logs from all components in a Kubernetes namespace.

## Quick Usage

### Basic Commands

```bash
# Get logs from SUSE Observability (last 100 lines)
./get-namespace-logs.sh suse-observability

# Get complete logs from all pods
./get-namespace-logs.sh suse-observability -t all

# Get logs from the last hour
./get-namespace-logs.sh suse-observability -s 1h

# Get logs from last 30 minutes with only 50 lines per container
./get-namespace-logs.sh suse-observability -s 30m -t 50

# Save logs to custom directory
./get-namespace-logs.sh suse-observability -o /tmp/observability-logs

# Follow logs in real-time (interactive mode)
./get-namespace-logs.sh suse-observability -f

# Get previous container logs (useful for crashed containers)
./get-namespace-logs.sh suse-observability -p
```

### Advanced Examples

```bash
# Troubleshooting a deployment issue - get all logs from last 2 hours
./get-namespace-logs.sh suse-observability -s 2h -t all -o ./troubleshooting

# Get logs without timestamps (cleaner output)
./get-namespace-logs.sh suse-observability --no-timestamps

# Get logs from last deployment (previous containers + current)
./get-namespace-logs.sh suse-observability -p -s 1h
```

## Output Structure

The script creates a timestamped directory structure:

```
logs/
└── suse-observability_20250917_142730/
    ├── 00_SUMMARY.txt                                    # Overview of collection
    ├── suse-observability-server-xxx_server.log         # Main server logs
    ├── suse-observability-server-xxx_init-stackpacks.log # Init container logs
    ├── suse-observability-ui-xxx_ui.log                 # UI logs
    ├── suse-observability-ui-xxx_exporter.log           # UI exporter logs
    ├── suse-observability-correlate-xxx_correlate.log   # Correlate service logs
    └── ... (one file per container)
```

## Common Troubleshooting Scenarios

### 1. Pod Startup Issues
```bash
# Get init container logs and current state
./get-namespace-logs.sh suse-observability -t all -p
```

### 2. Performance Problems
```bash
# Get recent logs with timestamps for analysis
./get-namespace-logs.sh suse-observability -s 15m
```

### 3. Application Crashes
```bash
# Get previous container logs
./get-namespace-logs.sh suse-observability -p -t all
```

### 4. Live Monitoring
```bash
# Follow logs from a specific pod interactively
./get-namespace-logs.sh suse-observability -f
```

## Integration with Other Tools

### Analyze Logs with grep
```bash
# Collect logs first
./get-namespace-logs.sh suse-observability -s 1h

# Then analyze
find logs/ -name "*.log" -exec grep -l "ERROR" {} \;
find logs/ -name "*.log" -exec grep -H "OutOfMemory" {} \;
```

### Compress Logs for Sharing
```bash
# Collect and compress
./get-namespace-logs.sh suse-observability -s 2h -o /tmp/logs
cd /tmp/logs
tar -czf suse-observability-logs.tar.gz suse-observability_*/
```

## Script Options Reference

| Option | Description | Example |
|--------|-------------|---------|
| `-o, --output-dir` | Directory to save logs | `-o /tmp/logs` |
| `-t, --tail` | Lines to show (or 'all') | `-t 200` or `-t all` |
| `-s, --since` | Show logs newer than duration | `-s 1h`, `-s 30m`, `-s 2h30m` |
| `-p, --previous` | Get previous container logs | `-p` |
| `-f, --follow` | Follow logs in real-time | `-f` |
| `--no-timestamps` | Remove timestamps | `--no-timestamps` |
| `-h, --help` | Show help | `-h` |

## Time Duration Format

The `--since` option accepts various time formats:
- `5s` - 5 seconds
- `10m` - 10 minutes  
- `2h` - 2 hours
- `1d` - 1 day
- `1h30m` - 1 hour 30 minutes

## Tips

1. **Start Small**: Use `-t 50 -s 30m` for quick diagnostics
2. **Use Follow Mode**: `-f` for real-time troubleshooting
3. **Previous Logs**: Always use `-p` when investigating crashes
4. **Save Everything**: Use `-t all` when collecting logs for support tickets
5. **Timestamps**: Keep timestamps enabled for correlation with monitoring data

## Support

The script automatically handles:
- Multi-container pods
- Init containers
- Failed/crashed containers
- Pods without logs
- Permission issues

For any issues, check the colored output messages which provide detailed feedback about what's happening during log collection.
