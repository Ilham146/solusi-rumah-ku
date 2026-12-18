FROM node:26-bookworm-slim

WORKDIR /app
COPY package.json ./
COPY src ./src

EXPOSE 3001
CMD ["npm", "start"]