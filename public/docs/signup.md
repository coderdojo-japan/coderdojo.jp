# ☯️ Dojo 情報の掲載申請フォーム

<br>

CoderDojo として承認されたら、Dojo 情報を coderdojo.jp に掲載することができます。

- 🗾 日本各地の道場: [https://coderdojo.jp/#dojos](/#dojos)
- 🗺  地図で探す道場: [https://map.coderdojo.jp/](https://map.coderdojo.jp/)
- 📅 近日開催の道場: [https://coderdojo.jp/events](/events)
- 　<span style="color: grey; font-size: 80%; font-style: italic">(近日開催の道場は現在 <a href='https://connpass.com/' target='_blank' rel='noopener'>connpass</a> と <a href='https://www.doorkeeper.jp/' target='_blank' rel='noopener'>Doorkeeper</a> のみに対応しています)</span>

<div style="margin-top: 30px; text-align: center;">図1: 日本各地の道場 (<a href='/#dojos'>coderdojo.jp/#dojos</a>) への掲載例</div>
<a href='/#dojos'>
  <img loading='lazy' alt='CoderDojo 情報の掲載例'
   src='/img/cover_dojos.png'>
</a>

<div style="margin-top: 30px; text-align: center;">図2: DojoMap (<a href='https://map.coderdojo.jp/'>map.coderdojo.jp</a>) への掲載例</div>
<a href='https://map.coderdojo.jp/'>
  <img loading='lazy' alt='DojoMap の掲載例'
   src='/img/dojomap_ss.webp' >
</a>

<br>

CoderDojo Japan への掲載申請が承認されると、[パートナー法人](/#partners)が提供する [CoderDojo 向け支援プログラム](/kata#support)にお申し込みできるようになります。

- 🎁️ パートナー法人の各支援プログラム: [https://coderdojo.jp/kata#support](/kata#support)

<br>

CoderDojo の立ち上げ申請がまだお済みでない場合は、下記ページを参考に Dojo 申請をお願いします。

- ☯️ CoderDojo を立ち上げる: [https://coderdojo.jp/kata#startup](/kata#startup)


<br>

### [✅](#terms) 掲載にあたって、以下の点をご確認ください {#terms}

1. 財団により非アクティブと判断された場合、もしくは活動の様子が `{{ INACTIVE_THRESHOLD_IN_MONTH }}ヶ月間` 確認できない場合は非表示になります 😴
  - ☯️  [CoderDojo Japan - 道場別の活動記録まとめ](/dojos/activity)
  - 📜️ [CoderDojo Japan - CoderDojo が承認されているかを確認する方法](/docs/how-to-check-dojo-status)
  - <br>
1. 文字数やタグ数に上限があるため、申請内容を一部変更して掲載する場合があります 🙏
  - 📝 例: `scratch`&rarr;`Scratch`，`月１回開催`&rarr;`毎月開催`，`HTML5`&rarr;`HTML`，`生成AI`&rarr;`AI`，`マイクラ`&rarr;`Minecraft` など
  - <br>
1. 申請後もロゴ画像や説明文を更新できますので、まずは気軽にお申し込みください 📮✨
  - 🛠 [申請後に Dojo 情報を更新する方法 - GitHub](https://github.com/coderdojo-japan/coderdojo.jp#readme)
  - <br>
1. ロゴ画像は CoderDojo を多くの人に知ってもらうための活動で使わせていただくことがあります 📣
  - 🗺 [地図で CoderDojo を探す『DojoMap』 - GitHub](https://github.com/coderdojo-japan/map.coderdojo.jp#readme)


<br>

なおメールアドレス情報は掲載されず、連絡手段としてのみ使われます 🔐✨
他、ご不明な点などあれば `info@coderdojo.jp` までご連絡ください 💌💨

<br>

<iframe id="google-form" src="https://docs.google.com/forms/d/e/1FAIpQLSeq3k4q52gQgxf6emeqF9TYBXl_SxzhT87CUUoIc4uKNw2EYQ/viewform?embedded=true" width="100%" height="2750" data-return-on-reload frameborder="0" marginheight="0" marginwidth="0">読み込んでいます…</iframe>

<style>
  /* フォームの高さに 300px の余裕を足した値（必須の 9 問が空のまま送信を押すと、各問の下にエラー文が出て伸びる）。短いと iframe の中でスクロールが起き、ページのスクロールが引っかかる。
     フォームの高さは iframe の幅ごとに Google フォームの URL を直接開いて測った（2026年12月: 720px で 2448px、450px で 2791px、290px で 3493px）。
     設問を変えたら測り直す。送信後は app/assets/javascripts/pages.js が iframe の先頭へ戻す */
  #google-form { height: 2750px; }
  @media (max-width: 768px) { #google-form { height: 3100px; } }
  @media (max-width: 480px) { #google-form { height: 3800px; } }
</style>
