package com.elections.promoter.voter;

import java.util.List;
import java.util.concurrent.ThreadLocalRandom;

/** Positive messages shown to a promoter after each submission. */
public final class Encouragements {

    private static final List<String> MESSAGES = List.of(
            "Amazing work! Every single vote brings us closer to victory. 🚀",
            "You're on fire! Thank you for your incredible effort. 🔥",
            "Another one secured! Your dedication is what makes this campaign strong. 💪",
            "Legend! The team is lucky to have you. 🌟",
            "That's how it's done! Keep the momentum going. ⚡",
            "Your hard work is paying off, one conversation at a time. 🙌",
            "Brilliant! Every voice you bring counts more than you know. 🗳️",
            "Unstoppable! Thank you for believing in our candidate. 🏆",
            "Great job! You're turning conversations into change. ✨",
            "Fantastic effort! We see you, and we appreciate you. 💜",
            "Victory is built by people like you. Thank you! 🎉",
            "Wow, you're making a real difference out there! 🌍",
            "Another step closer! Your energy is contagious. 😄",
            "Superstar move! The whole team thanks you. ⭐",
            "Keep shining! Every name you add is a brick in our success. 🧱",
            "Incredible! Your persistence is inspiring the whole team. 🙏",
            "Nicely done! Small wins like this win elections. 📈",
            "You rock! Thank you for giving your time and heart to this. ❤️"
    );

    private Encouragements() {}

    public static String random() {
        return MESSAGES.get(ThreadLocalRandom.current().nextInt(MESSAGES.size()));
    }
}
