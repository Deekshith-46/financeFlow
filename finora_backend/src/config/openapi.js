export const openapi = {
  openapi: '3.0.3',
  info: {
    title: 'Finora API',
    version: '1.0.0',
    description:
      'JWT-authenticated REST API for Finora. Every private operation is scoped to the authenticated user ID.',
  },
  servers: [{ url: '/api/v1', description: 'Current server' }],
  components: {
    securitySchemes: {
      bearerAuth: {
        type: 'http',
        scheme: 'bearer',
        bearerFormat: 'JWT',
      },
    },
    schemas: {
      Error: {
        type: 'object',
        properties: {
          error: {
            type: 'object',
            properties: {
              code: { type: 'string' },
              message: { type: 'string' },
              details: { type: 'array', items: { type: 'object' } },
            },
            required: ['code', 'message'],
          },
        },
        required: ['error'],
      },
      Session: {
        type: 'object',
        properties: {
          accessToken: { type: 'string' },
          refreshToken: { type: 'string' },
          accessTokenType: { type: 'string' },
          expiresIn: { type: 'string' },
          user: { type: 'object' },
        },
      },
    },
  },
  security: [{ bearerAuth: [] }],
  paths: {
    '/health': {
      get: {
        summary: 'Health check',
        responses: {
          200: { description: 'Server and database status' },
        },
      },
    },
    '/auth/register': {
      post: {
        summary: 'Create a new user account',
        responses: {
          201: { description: 'Authentication session created' },
          400: { description: 'Validation error' },
          409: { description: 'User already exists' },
        },
      },
    },
    '/auth/login': {
      post: {
        summary: 'Authenticate with username or email',
        responses: {
          200: { description: 'Authentication session' },
          401: { description: 'Invalid credentials' },
        },
      },
    },
    '/auth/refresh': {
      post: {
        summary: 'Rotate a refresh token',
        responses: {
          200: { description: 'New access token' },
          401: { description: 'Invalid refresh token' },
        },
      },
    },
    '/auth/me': {
      get: {
        summary: 'Get the authenticated profile',
        responses: {
          200: { description: 'Profile and settings' },
        },
      },
    },
    '/settings': {
      get: {
        summary: 'Return the authenticated user settings',
        responses: { 200: { description: 'Settings object' } },
      },
      patch: {
        summary: 'Update settings for the authenticated user',
        responses: { 200: { description: 'Updated settings' } },
      },
    },
    '/income/transactions': {
      get: {
        summary: 'List income transactions for the authenticated user',
        parameters: [
          { name: 'accountId', in: 'query', schema: { type: 'string' }, description: 'Filter by account ObjectId or "unassigned"' },
          { name: 'categoryId', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer' } },
          { name: 'limit', in: 'query', schema: { type: 'integer' } },
        ],
        responses: { 200: { description: 'Transaction list' } },
      },
      post: {
        summary: 'Create an income transaction (optionally linked to an active account via accountId)',
        responses: {
          201: { description: 'Created transaction' },
          403: { description: 'Account does not belong to user' },
          422: { description: 'Archived account or currency mismatch' },
        },
      },
    },
    '/income/transactions/{id}': {
      patch: {
        summary: 'Update an income transaction with account ownership and currency validation',
        responses: {
          200: { description: 'Updated transaction' },
          403: { description: 'Account does not belong to user' },
          422: { description: 'Archived account or currency mismatch' },
        },
      },
    },
    '/expense/transactions': {
      get: {
        summary: 'List expense transactions for the authenticated user',
        parameters: [
          { name: 'accountId', in: 'query', schema: { type: 'string' }, description: 'Filter by account ObjectId or "unassigned"' },
          { name: 'categoryId', in: 'query', schema: { type: 'string' } },
          { name: 'page', in: 'query', schema: { type: 'integer' } },
          { name: 'limit', in: 'query', schema: { type: 'integer' } },
        ],
        responses: { 200: { description: 'Transaction list' } },
      },
      post: {
        summary: 'Create an expense transaction (optionally linked to an active account via accountId)',
        responses: {
          201: { description: 'Created transaction' },
          403: { description: 'Account does not belong to user' },
          422: { description: 'Archived account or currency mismatch' },
        },
      },
    },
    '/expense/transactions/{id}': {
      patch: {
        summary: 'Update an expense transaction with account ownership and currency validation',
        responses: {
          200: { description: 'Updated transaction' },
          403: { description: 'Account does not belong to user' },
          422: { description: 'Archived account or currency mismatch' },
        },
      },
    },
    '/accounts': {
      get: {
        summary: 'List accounts for the authenticated user (?archived=false excludes archived)',
        responses: { 200: { description: 'Account list' } },
      },
      post: {
        summary: 'Create a financial account (initialized at zero balance; balances derive strictly from transactions)',
        responses: { 201: { description: 'Created account' } },
      },
    },
    '/accounts/{id}': {
      get: { summary: 'Get account by ID', responses: { 200: { description: 'Account object' } } },
      put: { summary: 'Update or archive/restore an account', responses: { 200: { description: 'Updated account' } } },
      delete: { summary: 'Soft-delete or archive account with linked transactions', responses: { 200: { description: 'Archived' }, 204: { description: 'Deleted' } } },
    },
    '/accounts/{id}/summary': {
      get: {
        summary: 'Computed account balance summary (income + transfersIn - expenses - transfersOut +/- adjustments)',
        responses: { 200: { description: 'Account balance summary' } },
      },
    },
    '/accounts/{id}/transactions': {
      get: {
        summary: 'Paginated income and expense transaction history for an account',
        responses: { 200: { description: 'Paginated transaction list' } },
      },
    },
    '/sync/push': {
      post: {
        summary: 'Push idempotent offline sync operations (categories, accounts, transactions)',
        responses: { 200: { description: 'Sync operation acknowledgements' } },
      },
    },
    '/sync/pull': {
      get: {
        summary: 'Pull incremental sync changes since cursor',
        responses: { 200: { description: 'Sync change feed' } },
      },
    },
    '/analytics/dashboard': {
      get: {
        summary: 'Dashboard summary including account-wise balances and recent transactions',
        responses: { 200: { description: 'Dashboard data' } },
      },
    },
  },
};
