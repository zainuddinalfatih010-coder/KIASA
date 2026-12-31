'use strict'
// Vercel entry. Static files come from public/, every other route from the shared handler.
module.exports=require('../platform/server.cjs').handler()
