const express = require('express');
const router = express.Router();
const prisma = require('../db');

// GET /transactions
router.get('/', async (req, res) => {
  try {
    const { limit = 50, type, category } = req.query;
    const where = {};
    if (type) where.type = type;
    if (category) where.category = category;

    const list = await prisma.transaction.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: parseInt(limit, 10),
    });

    res.json({ success: true, count: list.length, data: list });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

// GET /transactions/summary
router.get('/summary', async (req, res) => {
  try {
    const transactions = await prisma.transaction.findMany();
    let totalIncome = 0;
    let totalExpense = 0;

    transactions.forEach((t) => {
      if (t.type === 'income') totalIncome += t.amount;
      else totalExpense += t.amount;
    });

    res.json({
      success: true,
      totalIncome,
      totalExpense,
      balance: totalIncome - totalExpense,
      totalCount: transactions.length,
    });
  } catch (err) {
    res.status(500).json({ error: err.message });
  }
});

module.exports = router;
