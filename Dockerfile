FROM node:18-alpine
WORKDIR /app

# Copy all files
COPY . .

# Install server dependencies
WORKDIR /app/server
RUN npm install

# Install client dependencies and build
WORKDIR /app/client
RUN npm install
RUN npm run build

# Move back to app root
WORKDIR /app

EXPOSE 4000

CMD ["node", "server/src/server.js"]
