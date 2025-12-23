# Docker Deployment Guide

## Quick Start

1. **Clone the repository:**
   ```bash
   git clone git@github.com:tobiasbischoff/cloudlib.git
   cd cloudlib
   ```

2. **Create your books directory:**
   ```bash
   mkdir -p books
   # Copy your EPUB files into books/
   cp /path/to/your/*.epub books/
   ```

3. **Generate secret key:**
   ```bash
   # Create .env file
   cp .env.example .env

   # Generate a secret key
   docker-compose run --rm web bin/rails secret

   # Copy the output and add it to .env:
   # SECRET_KEY_BASE=<generated_key>
   ```

4. **Build and start the container:**
   ```bash
   docker-compose up -d
   ```

5. **Create first user:**
   ```bash
   docker-compose exec web bin/rails runner "User.create(email_address: 'admin@example.com', password: 'changeme123', password_confirmation: 'changeme123')"
   ```

6. **Access the app:**
   Open http://localhost:3000 in your browser

## Container Details

### Volumes

- `./books:/rails/books` - Your EPUB files (read-only mount recommended)
- SQLite database is stored inside the container (ephemeral)

### Ports

- `3000:80` - Web interface

### Environment Variables

- `SECRET_KEY_BASE` - Required for production (generate with `bin/rails secret`)
- `RAILS_MASTER_KEY` - Optional, for encrypted credentials

## Management Commands

### View logs:
```bash
docker-compose logs -f web
```

### Access Rails console:
```bash
docker-compose exec web bin/rails console
```

### Run book discovery manually:
```bash
docker-compose exec web bin/rails runner "BookDiscoveryJob.perform_now"
```

### Restart container:
```bash
docker-compose restart web
```

### Stop container:
```bash
docker-compose down
```

### Rebuild after code changes:
```bash
docker-compose build
docker-compose up -d
```

## Production Deployment

For production, it's recommended to:

1. **Use a persistent volume for SQLite:**
   ```yaml
   # In docker-compose.yml, uncomment:
   volumes:
     - db_data:/rails/storage
   ```

2. **Set proper secrets:**
   ```bash
   # Use strong secret key
   SECRET_KEY_BASE=$(docker-compose run --rm web bin/rails secret)
   ```

3. **Use read-only books mount:**
   ```yaml
   volumes:
     - ./books:/rails/books:ro
   ```

4. **Enable SSL/TLS:**
   Use a reverse proxy like nginx or Traefik

## Troubleshooting

### Books not appearing:
```bash
# Check if books directory is mounted correctly
docker-compose exec web ls -la /rails/books

# Trigger manual scan
docker-compose exec web bin/rails runner "BookDiscoveryJob.perform_now"
```

### Permission errors:
```bash
# Ensure books directory is readable
chmod 755 books/
chmod 644 books/*.epub
```

### Database errors:
```bash
# Reset database (WARNING: deletes all data)
docker-compose exec web bin/rails db:reset
```

## Updating

```bash
git pull origin main
docker-compose build
docker-compose up -d
```

## Backup

**SQLite Database:**
```bash
docker-compose exec web sqlite3 /rails/storage/production.sqlite3 ".backup /tmp/backup.db"
docker cp $(docker-compose ps -q web):/tmp/backup.db ./backup-$(date +%Y%m%d).db
```

**Cover Images:**
```bash
docker cp $(docker-compose ps -q web):/rails/public/covers ./covers-backup
```
