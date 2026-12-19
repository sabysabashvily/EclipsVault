# სადიპლომო პროექტის დოკუმენტაცია

# EclipsVault — საიდუმლო მონაცემების მართვის სისტემა

## პროექტის მიზანი

პროექტის მიზანია შეიქმნას ვებ-აპლიკაცია, რომელსაც ორგანიზაცია საკუთარ სერვერზე აყენებს (self-hosted) და
რომელიც ინახავს და მართავს საიდუმლო მონაცემებს: პაროლებს, API გასაღებებს, მონაცემთა ბაზასთან
დაკავშირების სტრიქონებს, სერტიფიკატებს და სხვა მგრძნობიარე ინფორმაციას. ყოველი საიდუმლო ინახება
დაშიფრული სახით. ყოველ მოთხოვნაზე სისტემა თავად წყვეტს, აქვს თუ არა მომხმარებელს მისი ნახვის უფლება,
ხოლო ყოველი წვდომა იწერება აუდიტის ჟურნალში, რომლის ფარულად შეცვლაც შეუძლებელია.

სისტემა განკუთვნილია იმ გუნდებისთვის, რომლებსაც საიდუმლოებების გარე ღრუბლოვან სერვისში შენახვა არ
შეუძლიათ ან არ სურთ და რომლებსაც აუდიტისა და შესაბამისობის (compliance) მოთხოვნები აქვთ. მომხმარებელი
ხედავს და იყენებს მხოლოდ იმ საიდუმლოებებს, რომლებზეც ამის უფლებას აძლევს მისი დაშვების დონე, პროექტი,
ქსელი და დრო. აპლიკაციები საიდუმლოებებს იღებენ API გასაღებით. ადმინისტრატორი მართავს მომხმარებლებს,
სანდო ქსელებს, სერვისულ ანგარიშებს და დაშიფვრის გასაღებებს, ხოლო სისტემა თავად აღმოაჩენს და ბლოკავს
შეჭრის მცდელობებს.

მომხმარებლის ინტერფეისი ეტაპობრივად გადადის სერვერზე დარენდერებული გვერდებიდან (ASP.NET Core MVC/Razor)
Angular აპლიკაციაზე, განყოფილება-განყოფილებით. ორივე ერთსა და იმავე სესიაზე მუშაობს, ამიტომ
მომხმარებლისთვის გადასვლა შეუმჩნეველია.

სისტემა უნდა იყოს მარტივი მოხმარებისთვის და უზრუნველყოფდეს მონაცემების უსაფრთხო შენახვასა და
დამუშავებას.

## ტექნიკური მოთხოვნები

**Back-end:**

- პროგრამირების ენა: C#
- Framework: ASP.NET Core (.NET 10): MVC და Web API
- არქიტექტურა: Clean Architecture (Web → Infrastructure → Core); Core არ იყენებს არცერთ გარე პაკეტს
- მონაცემთა ბაზა: Microsoft SQL Server (ნაგულისხმევი) ან PostgreSQL
- ORM: Entity Framework Core 10, მიგრაციებით ორივე ბაზისთვის
- ქეშირება და საერთო მდგომარეობა: Redis (აქტიური სესიები, გაუქმებული სესიები, დაბლოკილი IP მისამართები, ქეში)
- დაშიფვრა: AES-256-GCM (envelope encryption), პაროლების ჰეშირება Argon2id-ით; მთავარი გასაღები (KEK) გარემოს ცვლადიდან ან HashiCorp Vault Transit-იდან
- ავთენტიფიკაცია: cookie სესია, TOTP ორფაქტორიანი ავთენტიფიკაცია, Passkey (WebAuthn), არასავალდებულო SSO OpenID Connect-ით (Keycloak)
- ლოგირება: Serilog
- ელფოსტა: SMTP (დეველოპმენტის გარემოში Mailpit)
- სურათების დამუშავება: SkiaSharp (პროფილის ფოტო), QR კოდები: QRCoder
- ტესტირება: xUnit, Testcontainers (ნამდვილი SQL Server, PostgreSQL და Redis კონტეინერებში)
- დამხმარე ხელსაწყოები: Docker, Docker Compose, GitHub Actions (CI)

**Front-end:**

- Framework: Angular 22 (standalone კომპონენტები, signals)
- ენა: TypeScript
- მარშრუტიზაცია: Angular Router, გვერდები იტვირთება საჭიროებისამებრ (lazy loading)
- API ტიპები: გენერირდება სერვერის OpenAPI დოკუმენტიდან (openapi-typescript)
- ტესტირება: Vitest (unit), Playwright (end-to-end)
- კოდის ხარისხი: ESLint, Prettier
- გაშვებისას მხოლოდ `@angular/*`, `rxjs` და `tslib` პაკეტები გამოიყენება, გარე UI ბიბლიოთეკების გარეშე

## მომხმარებელთა როლები

- ადმინისტრატორი (Administrator)
- მომხმარებელი (Vault account)
- სერვისული ანგარიში (Service account)

როლი განისაზღვრება მომხმარებლის დაშვების დონით (clearance): ადმინისტრატორია ის, ვისაც `TopSecret` დონე აქვს.
სხვა მომხმარებლებს აქვთ `Standard`, `Elevated` ან `Secret` დონე და მიკუთვნებული არიან ერთ პროექტს. სერვისული
ანგარიში აპლიკაციაა და არა ადამიანი: სესია არ აქვს, სისტემას მიმართავს API გასაღებით.

სისტემაში თვითრეგისტრაცია განზრახ არ არსებობს: ანგარიშს ქმნის ადმინისტრატორი, რადგან საიდუმლოებების საცავში
შესვლის უფლება ორგანიზაციამ უნდა გასცეს და არა თავად მომხმარებელმა.

## მთავარი ფუნქციონალი

### ავთენტიფიკაცია და სესიები

- სისტემაში შესვლა მომხმარებლის სახელით და პაროლით
- სავალდებულო მეორე ფაქტორი: ავთენტიფიკატორის კოდი (TOTP) ან აღდგენის კოდი
- შესვლა Passkey-ით (WebAuthn), რომელიც ორივე ფაქტორს ერთად ანაცვლებს
- არასავალდებულო SSO OpenID Connect-ით (Keycloak)
- ანგარიშის დროებითი დაბლოკვა წარუმატებელი მცდელობების შემდეგ
- სესიის დაუყოვნებლივ გაუქმება (გასვლა ყველა მოწყობილობიდან)
- ადმინისტრატორის საგანგებო აღდგენა (break-glass) დაბლოკილი ქსელიდან

მომხმარებელი სისტემაში შედის პაროლით, რის შემდეგაც მეორე ფაქტორი აუცილებელია: ავთენტიფიკატორის აპლიკაციის
კოდი ან ერთჯერადი აღდგენის კოდი. Passkey ორივე ფაქტორს ერთდროულად ადასტურებს. პაროლები ინახება Argon2id
ჰეშის სახით და ცნობილ გაჟონილ პაროლებთან შედარდება. რამდენიმე წარუმატებელი მცდელობის შემდეგ ანგარიში
დროებით იბლოკება, ხოლო შესვლის მოთხოვნებს რაოდენობრივი შეზღუდვა (rate limiting) აქვს.

ბრაუზერი არცერთ ტოკენს არ ინახავს: Angular აპლიკაცია მუშაობს `HttpOnly`, `Secure` cookie სესიით, ხოლო ყველა
ცვლილების მოთხოვნა დაცულია CSRF ტოკენით. ყოველი სესია რეგისტრირდება სერვერზე (Redis-ში), ამიტომ
შესაძლებელია ნებისმიერი სესიის დაუყოვნებლივ გაუქმება: გაუქმებული სესია მომდევნო მოთხოვნაზევე წყვეტს
მუშაობას. SSO-ს გამოყენებისას გარე პროვაიდერი მხოლოდ ადასტურებს, ვინ არის მომხმარებელი; შესვლის უფლებას
ისევ EclipsVault წყვეტს.

### საიდუმლოებების მართვა

- საიდუმლოს შექმნა (სახელი, პროექტი, გარემო, მგრძნობიარობის დონე, ვადა)
- საიდუმლოებების სიისა და მეტამონაცემების ნახვა, ძიება
- საიდუმლოს მნიშვნელობის გახსნა (reveal)
- მნიშვნელობის განახლება (rotation) და წინა ვერსიების ისტორია
- წინა ვერსიის ნახვა და აღდგენა
- წაშლა და კრიპტოგრაფიული განადგურება (crypto-shredding)
- ვადის გასვლამდე შეხსენება ელფოსტით

თითოეულ საიდუმლოს აქვს პროექტი, გარემო (`Development`, `Staging`, `Production`) და მგრძნობიარობის დონე
(`Internal`, `Confidential`, `Secret`, `TopSecret`). სიაში მომხმარებელი ხედავს მხოლოდ მისთვის ნებადართულ
საიდუმლოებებს, რადგან საიდუმლოს სახელიც კი ამჟღავნებს, რა არსებობს და რა ღირს. მნიშვნელობის გახსნა ცალკე
მოქმედებაა და ყოველთვის აუდიტში იწერება. მაღალი მგრძნობიარობის საიდუმლოს გახსნამდე, თუ ბოლო ძლიერი შესვლა
დიდი ხნის წინ იყო, სისტემა ხელახლა ითხოვს მეორე ფაქტორს (step-up).

ყოველი განახლებისას წინა მნიშვნელობა დაშიფრული ვერსიის სახით ინახება, ამიტომ შესაძლებელია ძველი ვერსიის
ნახვა ან აღდგენა. კრიპტოგრაფიული განადგურებისას იშლება საიდუმლოს დაშიფვრის გასაღები და მნიშვნელობის
აღდგენა შეუძლებელი ხდება, თუნდაც ბაზის სარეზერვო ასლიდან. ფონური სერვისი ამოწმებს ვადებს და მფლობელს
ელფოსტით აცნობებს ვადის მოახლოებას.

### დაშიფვრა

- თითოეულ საიდუმლოს საკუთარი დაშიფვრის გასაღები (DEK), AES-256-GCM
- DEK ინახება მთავარი გასაღებით (KEK) დაშიფრული სახით (envelope encryption)
- KEK გარემოს ცვლადიდან ან HashiCorp Vault Transit-იდან
- მთავარი გასაღების როტაცია

საიდუმლოს მნიშვნელობა იშიფრება მისივე ერთჯერადი გასაღებით (DEK), ხოლო ეს გასაღები, თავის მხრივ, იშიფრება
მთავარი გასაღებით (KEK), რომელიც ბაზაში არასოდეს ინახება. ბაზის მოპარვა მთავარი გასაღების გარეშე
საიდუმლოებებს არ ამჟღავნებს. მთავარი გასაღების როტაციისას ხელახლა იშიფრება მხოლოდ DEK-ები და არა თავად
საიდუმლოებები.

### წვდომის კონტროლი (ABAC)

- მომხმარებლის დაშვების დონის შედარება საიდუმლოს მგრძნობიარობასთან
- პროექტის შესაბამისობის შემოწმება
- `Production` საიდუმლოებებზე წვდომა მხოლოდ ნებადართულ დროს
- წვდომა მხოლოდ სანდო ქსელებიდან (IP / CIDR)
- API გასაღების დამატებითი შეზღუდვები

წვდომის კონტროლი ეფუძნება ატრიბუტებს (Attribute-Based Access Control): მარტო როლი საკმარისი არ არის. ყოველ
მოთხოვნაზე სისტემა ადარებს მომხმარებლის ატრიბუტებს (დაშვების დონე, პროექტი), საიდუმლოს ატრიბუტებს
(მგრძნობიარობა, პროექტი, გარემო) და მოთხოვნის კონტექსტს (IP მისამართი, დრო). თუ რომელიმე წესი არ
სრულდება, წვდომა უარყოფილია და მიზეზები აუდიტში იწერება. წესების ძრავა დამოუკიდებელი კლასია Core შრეში,
ამიტომ მისი ყველა შემთხვევა unit ტესტებით მოწმდება.

### გაზიარება და წვდომის მოთხოვნები

- საიდუმლოს გაზიარება სხვა მომხმარებლისთვის, სურვილისამებრ ვადით
- გაზიარების გაუქმება
- „ჩემთან გაზიარებული“ და „ჩემ მიერ გაზიარებული“ სიები
- წვდომის მოთხოვნა სხვა პროექტის საიდუმლოზე
- მოთხოვნის დამტკიცება, უარყოფა ან გაუქმება

მომხმარებელს შეუძლია კონკრეტული საიდუმლო გაუზიაროს სხვა მომხმარებელს, შეუზღუდავად ან განსაზღვრულ
თარიღამდე. გაზიარება მხოლოდ პროექტის შეზღუდვას ხსნის: მიმღების დაშვების დონე, ქსელი და დრო მაინც
მოწმდება. ვადაგასული გაზიარება არანაირ წვდომას არ იძლევა და აღარსად ჩანს.

თუ მომხმარებელს სხვა პროექტის საიდუმლოზე წვდომა ეკრძალება, მას შეუძლია მიზეზის მითითებით მოითხოვოს
წვდომა. მოთხოვნას განიხილავს ის, ვისაც თავად შეუძლია ამ საიდუმლოს გაზიარება. დამტკიცება ქმნის
გაზიარებას, ხოლო მოთხოვნა სრულდება მხოლოდ ერთ-ერთი შედეგით: დამტკიცებული, უარყოფილი ან გაუქმებული.

### დინამიკური საიდუმლოებები

- დროებითი მონაცემთა ბაზის მომხმარებლის შექმნა მოთხოვნისას (SQL Server)
- ვადის (TTL) განსაზღვრა და ავტომატური გაუქმება
- ნაადრევი გაუქმება
- აქტიური და დასრულებული იჯარების (lease) ნახვა

დინამიკური საიდუმლო არ ინახება წინასწარ: მოთხოვნისას სისტემა მონაცემთა ბაზაში ქმნის ახალ, დროებით
მომხმარებელს და პაროლს უბრუნებს მხოლოდ ერთხელ. შექმნილი პაროლი არასოდეს ინახება. ვადის გასვლისას
ფონური სერვისი ამ მომხმარებელს ბაზიდან შლის. თუ წაშლა ვერ მოხერხდა, იჯარა მოინიშნება როგორც
`RevocationFailed`, რათა ადმინისტრატორმა დაინახოს.

### სერვისული ანგარიშები და Public API

- სერვისული ანგარიშის შექმნა (სახელი, დაშვების დონე, პროექტი)
- API გასაღების გაცემა და გაუქმება
- გასაღების შეზღუდვა: დაშვების ზედა ზღვარი, პროექტი, მხოლოდ მეტამონაცემები, IP დიაპაზონები, ვადა
- საიდუმლოებების წაკითხვა ვერსიონირებული REST API-ით (`/api/v1`)

აპლიკაციები საიდუმლოებებს იღებენ Public API-ით, `Authorization: Bearer evk_…` ან `X-Api-Key` სათაურით.
API გასაღები მხოლოდ გაცემისას ჩანს ერთხელ, ბაზაში კი მისი ჰეში ინახება. API-ზე მოქმედებს ზუსტად იგივე ABAC
წესები, რაც ინტერფეისზე. Public API და Angular-ის UI API ერთმანეთისგან გამიჯნულია: UI API-ზე API გასაღებით
მოხვედრა შეუძლებელია.

### აუდიტის ჟურნალი

- ყოველი მნიშვნელოვანი მოქმედების აღრიცხვა (ვინ, რა, როდის, რომელი IP-დან)
- ჩანაწერების ჰეშების ჯაჭვი, რომელიც ცვლილებას ამჟღავნებს
- ხელმოწერილი საკონტროლო წერტილები (checkpoints)
- ჟურნალის მთლიანობის შემოწმება
- ჟურნალის ექსპორტი და დამოუკიდებელი შემოწმება ცალკე პროგრამით (AuditVerifier)

აუდიტი „fail-closed“ პრინციპით მუშაობს: თუ აუდიტის ჩანაწერის შენახვა ვერ ხერხდება, მოქმედებაც არ სრულდება.
საიდუმლოს გახსნა, რომლის აღრიცხვაც შეუძლებელია, გაშიფვრამდე წყდება. მონაცემების ცვლილება და მისი
აუდიტის ჩანაწერი ერთ ტრანზაქციაში ინახება. ყოველი ჩანაწერი შეიცავს წინა ჩანაწერის ჰეშს, ამიტომ ნებისმიერი
ჩანაწერის შეცვლა ან წაშლა ჯაჭვს არღვევს და შემოწმებისას ვლინდება. ექსპორტირებული ჟურნალის შემოწმება
შესაძლებელია ცალკე კონსოლის პროგრამით, აპლიკაციისა და ბაზის გარეშე.

### შეჭრისგან დაცვა

- ხაფანგი-საიდუმლოებები (honey tokens)
- IP მისამართების ავტომატური დაბლოკვა საეჭვო ქმედებისას
- სანდო ქსელების სია
- გაჟონილი პაროლების შემოწმება
- უსაფრთხოების HTTP სათაურები და მკაცრი Content Security Policy

სისტემაში შეიძლება არსებობდეს ხაფანგი-საიდუმლოებები, რომლებსაც კანონიერი მომხმარებელი არასოდეს ხსნის.
მათი გახსნის მცდელობა შეჭრად ითვლება: იწერება კრიტიკული აუდიტის ჩანაწერი და სესია მყისიერად უქმდება, ხოლო
თავდამსხმელი იღებს ჩვეულებრივ „ვერ მოიძებნა“ პასუხს, რათა ვერ მიხვდეს, რომ ხაფანგი ამოქმედდა.
დაბლოკილი მისამართიდან მოთხოვნები არ მუშავდება. ადმინისტრატორს შეუძლია დაბლოკვის მოხსნა, ხოლო თუ თავად
აღმოჩნდა დაბლოკილ ქსელში, საგანგებო აღდგენით (ყველა ფაქტორის ერთად წარდგენით) შედის.

### პროფილი და პირადი სივრცე

- პროფილის მართვა (სახელი, ფოტო)
- ელფოსტის შეცვლა ახალ მისამართზე გაგზავნილი კოდით დადასტურების შემდეგ
- პაროლის შეცვლა
- ავთენტიფიკატორის ხელახალი დაყენება და აღდგენის კოდების განახლება
- Passkey-ების დამატება და წაშლა
- შესული მოწყობილობების ნახვა და გამოსვლა სხვა მოწყობილობებიდან
- შესვლების ისტორია და პირადი აქტივობის ჟურნალი
- უსაფრთხოების შემოწმება (security checkup)
- ჩემი წვდომის მიმოხილვა
- პირადი მონაცემების ექსპორტი

შესვლის მეთოდის ნებისმიერი ცვლილება (პაროლი, ავთენტიფიკატორი, აღდგენის კოდები, Passkey, ელფოსტა)
ითხოვს ახალ დადასტურებას არსებული საშუალებით, ამიტომ მიტოვებულ, ღია სესიაზე ანგარიშის მითვისება
შეუძლებელია. ასეთი ცვლილების შემდეგ ძველი სესიები და დაუსრულებელი დადასტურებები ძალას კარგავს.
უსაფრთხოების შემოწმება მომხმარებელს აჩვენებს, რამდენად კარგად არის დაცული მისი ანგარიში და რა შეიძლება
გაუმჯობესდეს. მონაცემების ექსპორტი მოიცავს მხოლოდ მეტამონაცემებს და არასოდეს საიდუმლოებების
მნიშვნელობებს.

### ადმინისტრატორის პანელი

- მომხმარებლების მართვა (შექმნა, რედაქტირება, გააქტიურება/დეაქტივაცია, წაშლა)
- დაბლოკილი ანგარიშის განბლოკვა და ავთენტიფიკატორის გადაყენება
- მომხმარებლის ყველა სესიის იძულებითი დასრულება
- სანდო ქსელების და დაბლოკილი IP-ების მართვა
- სერვისული ანგარიშების მართვა
- აუდიტის ჟურნალის ნახვა, შემოწმება და ექსპორტი
- დაშიფვრის გასაღებების მდგომარეობა და როტაცია
- გაგზავნილი ელფოსტების ჟურნალი
- ლიცენზიის მდგომარეობა
- მიმოხილვის დაფა (dashboard)

ადმინისტრატორი ქმნის ანგარიშებს და ანიჭებს მათ დაშვების დონესა და პროექტს. ანგარიშის წაშლა ან
დეაქტივაცია მისი ყველა სესიის დაუყოვნებლივ გაუქმებას იწვევს. სანდო ქსელის დამატება ან წაშლა ცვლის
წვდომის საზღვარს, ამიტომ ის მონაცემის ცვლილებასთან ერთად, ერთ ტრანზაქციაში აღირიცხება. სისტემა
საკუთარი ხელმოწერილი, ოფლაინ ლიცენზიის გასაღებით მუშაობს. ლიცენზიის პრობლემა საიდუმლოებებზე წვდომას
არასოდეს აჩერებს.

### მომხმარებლის ინტერფეისი (Angular)

- აპლიკაციის ჩარჩო: გვერდითი მენიუ, ანგარიშის მენიუ, ბრძანებების პალიტრა
- ღია და მუქი თემა
- რესპონსიული დიზაინი კომპიუტერისა და მობილურისთვის
- ცენტრალიზებული შეცდომების დამუშავება (ProblemDetails)
- საერთო კომპონენტები (დადასტურების დიალოგი, ცარიელი მდგომარეობა, სტატუსის ხაზი)

Angular აპლიკაცია დაყოფილია განყოფილებებად (area): პროფილი, აქტივობა, შესვლები, მოწყობილობები, გაზიარება
და სხვ. თითოეული განყოფილება საჭიროებისამებრ იტვირთება, ხოლო საერთო კომპონენტები და სერვისები ცალკეა
გამოტანილი. აპლიკაციის მდგომარეობა (მიმდინარე მომხმარებელი, ხელმისაწვდომი განყოფილებები, გვერდის
მონაცემები და სტატუსი) იმართება Angular signals-ით სერვისებსა და გვერდებში. HTTP interceptor ყველა
შეცდომის პასუხს ერთიან ფორმატში გარდაქმნის, ხოლო CSRF ტოკენს Angular-ის ჩაშენებული XSRF მექანიზმი ამატებს.

Angular-ის guard-ები მხოლოდ მოხერხებულობისთვისაა: წვდომას ყოველთვის სერვერი ამოწმებს. აპლიკაციას იგივე
სერვერი ემსახურება (same origin) და ის მუშაობს მკაცრი Content Security Policy-ითა და Trusted Types-ით.
API-ს პასუხების ტიპები სერვერის OpenAPI დოკუმენტიდან გენერირდება, ხოლო CI ამოწმებს, რომ ისინი სერვერს
ემთხვევა. გადასვლა ეტაპობრივია (strangler pattern): ყოველი განყოფილება მთლიანად გადადის ძველი ინტერფეისიდან
Angular-ზე, ხოლო დანარჩენი მანამდე ძველ გვერდებზე რჩება.

### უსაფრთხოება და სისტემური ფუნქციები

- მოთხოვნების რაოდენობის შეზღუდვა შესვლისა და მგრძნობიარე ოპერაციებისთვის (rate limiting)
- შეცდომების ცენტრალიზებული დამუშავება და ლოგირება (Serilog)
- ფონური სერვისები (საიდუმლოებების ვადები, დინამიკური საიდუმლოებების გაუქმება, აუდიტის ჩაწერა)
- ბაზის სქემა EF Core მიგრაციებით (SQL Server და PostgreSQL)
- Unit, ინტეგრაციული და end-to-end ტესტები
- CI: build, ტესტები, დაუცველი პაკეტების შემოწმება, Docker image-ის აწყობა

თუ მოთხოვნის დამუშავებისას მოულოდნელი შეცდომა წარმოიქმნება, კლიენტი იღებს სტანდარტული ფორმატის პასუხს
(ProblemDetails) შიდა დეტალების გამჟღავნების გარეშე, ხოლო სრული ინფორმაცია ლოგში იწერება. სერვერი
production-ში ბაზის სქემას თავად არ ცვლის: მიგრაციებს deploy-ის პროცესი უშვებს, ხოლო აპლიკაცია გაშვებისას
ამოწმებს, რომ სქემა კოდს ემთხვევა. ინტეგრაციული ტესტები უშვებენ ნამდვილ აპლიკაციას production რეჟიმში
ნამდვილ SQL Server-ზე, ხოლო end-to-end ტესტები ბრაუზერით გადიან სრულ გზას, შესვლიდან და MFA-ს
დაყენებიდან დაწყებული.

## API Endpoints

**UI API** (იძახებს მხოლოდ Angular აპლიკაცია, სესიითა და CSRF ტოკენით):

```text
ME:
GET    /api/ui/me

PROFILE:
GET    /api/ui/profile
PATCH  /api/ui/profile/details
POST   /api/ui/profile/avatar          (multipart/form-data: ფოტო)
DELETE /api/ui/profile/avatar
POST   /api/ui/profile/sign-out-everywhere

PROFILE OPERATIONS (ანგარიშის დადასტურება):
POST   /api/ui/profile/operations
DELETE /api/ui/profile/operations/{operationId}
POST   /api/ui/profile/operations/{operationId}/verify
POST   /api/ui/profile/operations/{operationId}/passkey/begin
POST   /api/ui/profile/operations/{operationId}/passkey/complete

CREDENTIALS:
POST   /api/ui/profile/password
POST   /api/ui/profile/authenticator/reset
POST   /api/ui/profile/recovery-codes
POST   /api/ui/profile/passkeys/registration/begin
POST   /api/ui/profile/passkeys/registration/complete
DELETE /api/ui/profile/passkeys/{passkeyId}
POST   /api/ui/passwords/check-breached

EMAIL:
POST   /api/ui/profile/email/request
POST   /api/ui/profile/email/resend
POST   /api/ui/profile/email/confirm
DELETE /api/ui/profile/email/pending

SESSIONS:
GET    /api/ui/sessions
DELETE /api/ui/sessions/{sessionId}
POST   /api/ui/sessions/sign-out-others

ACTIVITY AND SECURITY:
GET    /api/ui/activity
GET    /api/ui/sign-ins
GET    /api/ui/security
GET    /api/ui/access

DATA:
GET    /api/ui/data
POST   /api/ui/data/export

SHARING:
GET    /api/ui/shared-with-me
GET    /api/ui/shared-by-me
DELETE /api/ui/shared-by-me/{shareId}

ACCESS REQUESTS (მიმდინარე ეტაპი):
GET    /api/ui/access-requests
POST   /api/ui/access-requests/{requestId}/approve
POST   /api/ui/access-requests/{requestId}/reject
POST   /api/ui/access-requests/{requestId}/withdraw
```

**Public API** (სერვისული ანგარიშები, API გასაღებით):

```text
SECRETS:
GET    /api/v1/secrets
GET    /api/v1/secrets/{id}
```

**სერვერზე დარენდერებული გვერდები**, რომლებიც ეტაპობრივად გადადის UI API-სა და Angular-ზე
(მარშრუტი: `/{controller}/{action}/{id?}`):

```text
ACCOUNT (შესვლა):
GET/POST /Account/Login
GET/POST /Account/Totp
GET/POST /Account/RecoveryCode
GET/POST /Account/EnrollTotp
POST     /Account/PasskeyLoginBegin
POST     /Account/PasskeyLoginComplete
GET/POST /Account/Recover
POST     /Account/ExternalLogin
GET      /Account/ExternalCallback
POST     /Account/Logout

SECRETS:
GET      /Secrets
GET      /Secrets/Search
GET      /Secrets/Details
GET/POST /Secrets/Create
POST     /Secrets/Reveal
POST     /Secrets/StepUpReveal
POST     /Secrets/Rotate
POST     /Secrets/RotateManaged
POST     /Secrets/RevealVersion
POST     /Secrets/RestoreVersion
POST     /Secrets/Grant
POST     /Secrets/RevokeGrant
POST     /Secrets/Delete

DYNAMIC SECRETS:
GET      /DynamicSecrets
POST     /DynamicSecrets/Issue
POST     /DynamicSecrets/Revoke

ACCESS REQUESTS:
GET      /AccessRequests
POST     /AccessRequests/Create
POST     /AccessRequests/Approve
POST     /AccessRequests/Reject
POST     /AccessRequests/Cancel

ADMIN:
GET      /Admin/Users
GET/POST /Admin/CreateUser
GET/POST /Admin/EditUser
POST     /Admin/SetEnabled
POST     /Admin/DeleteUser
POST     /Admin/ResetTotp
POST     /Admin/ForceLogout
POST     /Admin/Unlock
GET      /Admin/Networks
POST     /Admin/AddNetwork
POST     /Admin/RemoveNetwork
POST     /Admin/TrustCurrentIp
POST     /Admin/Unblock

SERVICE ACCOUNTS:
GET      /ServiceAccounts
GET/POST /ServiceAccounts/Create
GET      /ServiceAccounts/Details
POST     /ServiceAccounts/IssueKey
POST     /ServiceAccounts/RevokeKey
POST     /ServiceAccounts/SetEnabled
POST     /ServiceAccounts/Delete

AUDIT:
GET      /Audit
POST     /Audit/Verify
POST     /Audit/CreateCheckpoint
POST     /Audit/Export

OTHER:
GET      /                      (მიმოხილვის დაფა)
GET      /Encryption
POST     /Encryption/Rotate
GET      /Notifications
GET      /License
GET      /Profile/Avatar
```

## მონაცემთა მოდელები

NOTE: მომხმარებლების მართვისთვის ASP.NET Core Identity არ გამოიყენება. მომხმარებლის მოდელი, პაროლის
ჰეშირება (Argon2id), TOTP და Passkey სისტემაშივეა რეალიზებული, რათა ყოველი ცვლილება აუდიტის წესებს
დაემორჩილოს. ყველა იდენტიფიკატორი არის `Guid`, ხოლო ყველა დრო ინახება UTC-ში.

ეს არის მონაცემთა მოდელების მიმდინარე სტრუქტურა:

```text
User {
  id: guid
  username: string
  displayName: string
  normalizedEmail: string
  passwordHash: byte[]
  passwordSalt: byte[]
  totpSecret: string
  totpEnabled: boolean
  lastTotpStep: number
  clearance: enum [STANDARD, ELEVATED, SECRET, TOP_SECRET]
  projectKey: string
  credentialGeneration: number
  isDisabled: boolean
  failedAccessCount: number
  lockedUntilUtc: datetime
  avatarUpdatedAtUtc: datetime
  createdAtUtc: datetime
}

UserAvatar {
  userId: guid
  png: byte[]
  updatedAtUtc: datetime
}

PasskeyCredential {
  id: guid
  userId: guid
  credentialId: byte[]
  publicKey: byte[]
  signCount: number
  nickname: string
  createdAtUtc: datetime
}

MfaRecoveryCode {
  id: guid
  userId: guid
  codeHash: byte[]
  salt: byte[]
  createdAtUtc: datetime
  usedAtUtc: datetime
}

Secret {
  id: guid
  name: string
  projectKey: string
  environment: enum [DEVELOPMENT, STAGING, PRODUCTION]
  sensitivity: enum [INTERNAL, CONFIDENTIAL, SECRET, TOP_SECRET]
  ciphertext: byte[]
  wrappedDek: byte[]
  kekId: string
  algorithm: string
  isHoneyToken: boolean
  isShredded: boolean
  createdByUserId: guid
  createdAtUtc: datetime
  updatedAtUtc: datetime
  expiresAtUtc: datetime
  expiryNoticeSentForUtc: datetime
  rotationBackend: enum [SQL_SERVER]
  rotationPrincipal: string
}

SecretVersion {
  id: guid
  secretId: guid
  versionNumber: number
  ciphertext: byte[]
  wrappedDek: byte[]
  kekId: string
  algorithm: string
  archivedAtUtc: datetime
  archivedBy: string
  changeNote: string
}

SecretGrant {
  id: guid
  secretId: guid
  granteeUserId: guid
  granteeUsername: string
  issuerUserId: guid
  grantedBy: string
  createdAtUtc: datetime
  expiresAtUtc: datetime
}

AccessRequest {
  id: guid
  secretId: guid
  secretName: string
  projectKey: string
  requesterUserId: guid
  requesterUsername: string
  reason: string
  deniedReasons: string
  status: enum [PENDING, APPROVED, REJECTED, CANCELLED]
  createdAtUtc: datetime
  decidedAtUtc: datetime
  decidedBy: string
  decisionNote: string
}

DynamicSecretRole {
  id: guid
  name: string
  description: string
  projectKey: string
  environment: enum [DEVELOPMENT, STAGING, PRODUCTION]
  sensitivity: enum [INTERNAL, CONFIDENTIAL, SECRET, TOP_SECRET]
  backend: enum [SQL_SERVER]
  creationStatements: text
  revocationStatements: text
  defaultTtlMinutes: number
  maxTtlMinutes: number
  isEnabled: boolean
  createdAtUtc: datetime
}

DynamicSecretLease {
  id: guid
  roleId: guid
  roleName: string
  userId: guid
  username: string
  credentialIdentity: string     (პაროლი არ ინახება)
  issuedAtUtc: datetime
  expiresAtUtc: datetime
  closedAtUtc: datetime
  status: enum [ACTIVE, EXPIRED, REVOKED, REVOCATION_FAILED]
  revocationError: string
}

ServiceAccount {
  id: guid
  name: string
  clearance: enum [STANDARD, ELEVATED, SECRET, TOP_SECRET]
  projectKey: string
  isDisabled: boolean
  createdAtUtc: datetime
}

ApiKey {
  id: guid
  serviceAccountId: guid
  keyHash: string
  prefix: string
  clearanceCeiling: enum [STANDARD, ELEVATED, SECRET, TOP_SECRET]
  projectScope: string
  metadataOnly: boolean
  allowedCidrs: string
  createdAtUtc: datetime
  expiresAtUtc: datetime
  revokedAtUtc: datetime
  lastUsedAtUtc: datetime
}

TrustedNetwork {
  id: guid
  cidr: string
  label: string
  addedBy: string
  createdAtUtc: datetime
}

AuditLog {
  id: guid
  sequence: number
  timestampUtc: datetime
  userId: guid
  username: string
  sourceIp: string
  action: enum [SECRET_CREATED, SECRET_REVEALED, SECRET_SHARED, LOGIN_SUCCEEDED, LOGIN_FAILED, USER_CREATED, ...]
  resourceType: string
  resourceId: guid
  resourceName: string
  details: string
  isCritical: boolean
  previousHash: string
  entryHash: string
  hashVersion: number
}

AuditCheckpoint {
  id: guid
  sequence: number
  chainHeadHash: string
  signature: byte[]
  signingKeyId: string
  createdAtUtc: datetime
}

ProfileOperation {
  id: guid
  userId: guid
  sessionId: guid
  kind: enum [CHANGE_PASSWORD, RESET_AUTHENTICATOR, REPLACE_RECOVERY_CODES, ADD_PASSKEY, REMOVE_PASSKEY, CHANGE_EMAIL]
  credentialGeneration: number
  revocationVersion: string
  candidatePasswordHash: byte[]
  candidatePasswordSalt: byte[]
  passkeyNickname: string
  targetPasskeyId: guid
  targetEmail: string
  mailboxCodeHash: byte[]
  mailboxExpiresAtUtc: datetime
  mailboxFailures: number
  mailboxDelivered: boolean
  proofMethod: enum [PASSWORD_AND_AUTHENTICATOR_CODE, PASSWORD_AND_RECOVERY_CODE, PASSKEY]
  challenge: string
  challengePurpose: enum [ACCOUNT_VERIFICATION, REGISTRATION, SIGN_IN]
  challengeExpiresAtUtc: datetime
  createdAtUtc: datetime
  expiresAtUtc: datetime
  verifiedAtUtc: datetime
}

EmailVerificationSend {
  id: guid
  accountId: guid
  sourceHash: string
  sentAtUtc: datetime
}

EmailLog {
  id: guid
  toAddress: string
  subject: string
  body: text
  eventType: string
  transport: string
  status: enum [SENT, FAILED, SUPPRESSED]
  error: string
  createdAtUtc: datetime
}

FeatureEvaluation {
  featureKey: string
  startedAtUtc: datetime
}
```
