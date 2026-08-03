const express = require('express');
const cors = require('cors');
const nodemailer = require('nodemailer');
const path = require('path');
require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 5000;

// Middleware
app.use(cors());
app.use(express.json({ limit: '25mb' }));
app.use(express.urlencoded({ extended: true, limit: '25mb' }));

// Serve static frontend files
app.use(express.static(path.join(__dirname)));

// API Endpoint to send email with base64 snapshot attachment
app.post('/api/send-email', async (req, res) => {
    try {
        const { image, to, subject, message } = req.body;

        if (!image) {
            return res.status(400).json({ success: false, error: 'No image data provided.' });
        }

        const recipientEmail = to || process.env.RECIPIENT_EMAIL || '4819330@gmail.com';
        const emailSubject = subject || 'Instant AutoSnap Snapshot Captured';
        const senderEmail = process.env.SENDER_EMAIL || '4819330@gmail.com';
        const senderPassword = process.env.SENDER_PASSWORD;

        console.log(`[SERVER] Received snapshot dispatch request for <${recipientEmail}>`);

        // Check if sender credentials are configured
        if (!senderPassword || senderPassword === 'your_16_digit_app_password') {
            console.warn('[SERVER WARNING] SENDER_PASSWORD in .env is not configured with a valid Gmail App Password.');
            console.log('[SERVER SIMULATION] Image received successfully. Base64 length:', image.length);
            
            return res.status(200).json({
                success: true,
                mode: 'simulation',
                message: 'Snapshot received by server! Please update SENDER_PASSWORD in .env with your Gmail 16-digit App Password to send real inbox emails.',
                recipient: recipientEmail
            });
        }

        // Configure Nodemailer Transporter (Gmail SMTP)
        const transporter = nodemailer.createTransport({
            service: 'gmail',
            auth: {
                user: senderEmail,
                pass: senderPassword
            }
        });

        // Convert base64 data URL to buffer for attachment
        const base64Data = image.replace(/^data:image\/\w+;base64,/, '');
        const imageBuffer = Buffer.from(base64Data, 'base64');

        const mailOptions = {
            from: `"AutoSnap Camera Engine" <${senderEmail}>`,
            to: recipientEmail,
            subject: emailSubject,
            text: `${message || 'Auto-captured background snapshot.'}\n\nTime: ${new Date().toLocaleString()}`,
            html: `
                <div style="font-family: Arial, sans-serif; padding: 20px; background-color: #f4f4f5; color: #111;">
                    <h2 style="color: #4f46e5;">📸 AutoSnap Camera Captured</h2>
                    <p>${message || 'Automatic background camera snapshot.'}</p>
                    <p><strong>Timestamp:</strong> ${new Date().toLocaleString()}</p>
                    <hr style="border: 0; border-top: 1px solid #ddd; margin: 20px 0;">
                    <p>Snapshot attached below:</p>
                    <img src="cid:autosnap_image" alt="Snapshot" style="max-width: 100%; border-radius: 8px; border: 1px solid #ccc; box-shadow: 0 4px 10px rgba(0,0,0,0.1);"/>
                </div>
            `,
            attachments: [
                {
                    filename: `snapshot_${Date.now()}.jpg`,
                    content: imageBuffer,
                    cid: 'autosnap_image' // Embedded in HTML body
                }
            ]
        };

        const info = await transporter.sendMail(mailOptions);
        console.log('[SERVER SUCCESS] Email dispatched via Nodemailer. Message ID:', info.messageId);

        return res.status(200).json({
            success: true,
            mode: 'live',
            messageId: info.messageId,
            recipient: recipientEmail
        });

    } catch (err) {
        console.error('[SERVER ERROR] Nodemailer failed to send email:', err);
        return res.status(500).json({
            success: false,
            error: err.message || 'Failed to dispatch email.'
        });
    }
});

// Fallback to index.html for root requests
app.get('*', (req, res) => {
    res.sendFile(path.join(__dirname, 'index.html'));
});

app.listen(PORT, () => {
    console.log(`====================================================`);
    console.log(`  AutoSnap Server running on http://localhost:${PORT}`);
    console.log(`  Target Email: 4819330@gmail.com`);
    console.log(`====================================================`);
});
