import express from 'express';
import helmet from 'helmet';
import { HttpError } from './http.js';
import { authentication } from './routes/auth.js';
import { passengerRoutes } from './routes/passenger.js';
import { operationsRoutes } from './routes/operations.js';

export function createApp(database, options) {
  if (!options.secret || options.secret.length < 32) throw new Error('Set JWT_SECRET to at least 32 characters.');
  if (!Number.isInteger(options.sessionHours) || options.sessionHours < 1 || options.sessionHours > 168) {
    throw new Error('Set SESSION_HOURS to an integer from 1 to 168.');
  }
  const app = express();
  const {router,authorize} = authentication(database,options);
  if (options.behindHostingProxy) app.set('trust proxy', 1);
  app.disable('x-powered-by');
  app.use(helmet(),express.json({limit:'32kb'}));
  app.use((req,res,next) => { res.set('Cache-Control','no-store'); next(); });
  app.get('/api/health',async (req,res) => {
    await database.query('SELECT 1');
    res.json({status:'ready',data:'simulated'});
  });
  app.use('/api/auth',router);
  app.use('/api',authorize,operationsRoutes(database),passengerRoutes(database));
  app.use((req,res) => res.status(404).json({error:{code:'NOT_FOUND',message:'This API endpoint does not exist.'}}));
  app.use((error,req,res,next) => {
    if (res.headersSent) return next(error);
    if (error instanceof HttpError) return res.status(error.status).json({error:{code:error.code,message:error.message}});
    if (error.type === 'entity.parse.failed' || error.type === 'entity.too.large') {
      return res.status(error.status).json({error:{code:'INVALID_BODY',message:'Send a valid JSON request within the size limit.'}});
    }
    console.error('Request failed:',error.code ?? error.name);
    const transient = ['ECONNREFUSED','ECONNRESET','57P01','57014','ETIMEDOUT'].includes(error.code);
    res.status(transient ? 503 : 500).json({error:{code:'SERVER_ERROR',message:'MetroMate could not load your information. Please try again.'}});
  });
  return app;
}
