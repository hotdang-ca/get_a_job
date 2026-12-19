import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { encode as base64Encode } from "https://deno.land/std@0.168.0/encoding/base64.ts"

const corsHeaders = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

const GEMINI_MODEL = 'gemini-3.5-flash-lite'

serve(async (req) => {
    // Handle CORS preflight requests
    if (req.method === 'OPTIONS') {
        return new Response('ok', { headers: corsHeaders })
    }

    try {
        const { jobTitle, company, description, resumeUrl } = await req.json()

        // Get Gemini API key from environment
        const GEMINI_API_KEY = Deno.env.get('GEMINI_API_KEY')
        if (!GEMINI_API_KEY) {
            throw new Error('Gemini API key not configured')
        }

        // Build prompt
        let prompt = `Write a professional cover letter for the following job application:\n\n`
        prompt += `Job Title: ${jobTitle}\n`
        if (company) prompt += `Company: ${company}\n`
        if (description) prompt += `\nJob Description:\n${description}\n`

        if (resumeUrl) {
            prompt += `\nPlease review the attached resume as PDF, and write a cover letter that highlights how the candidate's experience and skills align with this position.`
        } else {
            prompt += `\nPlease write a professional cover letter for this position.`
        }

        prompt += `\n\nKeep the tone professional yet personable, and limit to 3-4 paragraphs.`

        // Fetch the resume PDF so we can send it to Gemini inline.
        // Only PDF files can be read by the model; other formats are skipped.
        let resumePart: Record<string, unknown> | null = null
        if (resumeUrl && /\.pdf(\?|#|$)/i.test(resumeUrl)) {
            const resumeResponse = await fetch(resumeUrl)
            if (!resumeResponse.ok) {
                throw new Error(`Could not download resume: ${resumeResponse.status}`)
            }
            const resumeBytes = new Uint8Array(await resumeResponse.arrayBuffer())
            resumePart = {
                inlineData: {
                    mimeType: 'application/pdf',
                    data: base64Encode(resumeBytes),
                },
            }
        } else if (resumeUrl) {
            console.warn('Resume is not a PDF; generating cover letter without it')
        }

        const parts: Record<string, unknown>[] = [{ text: prompt }]
        if (resumePart) parts.push(resumePart)

        // Call Gemini API
        const response = await fetch(
            `https://generativelanguage.googleapis.com/v1beta/models/${GEMINI_MODEL}:generateContent`,
            {
                method: 'POST',
                headers: {
                    'Content-Type': 'application/json',
                    'x-goog-api-key': GEMINI_API_KEY,
                },
                body: JSON.stringify({
                    systemInstruction: {
                        parts: [{
                            text: 'You are a helpful assistant that writes professional, compelling cover letters tailored to job descriptions and candidate backgrounds.',
                        }],
                    },
                    contents: [
                        {
                            role: 'user',
                            parts,
                        },
                    ],
                }),
            },
        )

        if (!response.ok) {
            const error = await response.text()
            throw new Error(`Gemini API error: ${error}`)
        }

        const data = await response.json()

        const candidate = data.candidates?.[0]
        const text = candidate?.content?.parts
            ?.filter((part: any) => typeof part.text === 'string')
            .map((part: any) => part.text)
            .join('')

        if (!text) {
            throw new Error('Invalid response from Gemini')
        }

        return new Response(
            JSON.stringify({ coverLetter: text }),
            {
                headers: {
                    ...corsHeaders,
                    'Content-Type': 'application/json'
                }
            }
        )
    } catch (error) {
        console.error('Error:', error)
        return new Response(
            JSON.stringify({
                error: error instanceof Error ? error.message : 'Unknown error'
            }),
            {
                status: 500,
                headers: {
                    ...corsHeaders,
                    'Content-Type': 'application/json'
                }
            }
        )
    }
})
